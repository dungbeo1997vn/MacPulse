import Foundation
import Observation

@MainActor
@Observable
final class OverviewModel {
    private(set) var samplingGeneration: UInt64 = 0
    private(set) var isSleeping = false
    private(set) var snapshot: OverviewSnapshot?
    var selectedAppID: AppInstanceID?
    var section: AppSection = .overview
    let forceQuit: ForceQuitService

    /// Cài đặt giám sát lưu cục bộ. Đổi sampling interval có hiệu lực từ nhịp kế.
    var monitorSettings: MonitorSettings {
        didSet { persistMonitorSettings() }
    }
    private(set) var historySamples: [HistorySample] = []
    /// Đợt đã kích hoạt, mới nhất trước.
    private(set) var alertEvents: [AlertEvent] = []
    private(set) var activeAlertKinds: Set<AlertKind> = []

    private let systemSampler = SystemSampler()
    private let engine = OverviewEngine()
    private let workloadEngine = WorkloadEngine()
    private let catalog = RunningApplicationCatalog()
    private let reference = SystemReference.current
    private let clock = ContinuousClock()
    private var systemCapturedAt: ContinuousClock.Instant?
    private var appsCapturedAt: ContinuousClock.Instant?
    private var workloadsCapturedAt: ContinuousClock.Instant?
    private var historyBuffer = SystemHistoryBuffer()
    private var alertEngine = AlertEngine()

    private var refreshInterval: Duration {
        monitorSettings.samplingInterval
    }

    init(
        refreshInterval: Duration = .seconds(2),
        forceQuit: ForceQuitService = .live,
        monitorSettings: MonitorSettings? = nil
    ) {
        self.forceQuit = forceQuit
        if let monitorSettings {
            self.monitorSettings = monitorSettings
        } else if let stored = Self.loadMonitorSettings() {
            self.monitorSettings = stored
        } else {
            var defaults = MonitorSettings()
            defaults.samplingIntervalSeconds = max(1, AlertEngine.seconds(of: refreshInterval))
            self.monitorSettings = defaults
        }
    }

    /// Independent tasks publish into one snapshot on the MainActor.
    func run(generation: UInt64) async {
        guard canPublish(generation) else { return }
        let session = UUID()
        async let system: Void = refreshSystem(generation: generation, session: session)
        async let apps: Void = refreshApps(generation: generation, session: session)
        async let workloads: Void = refreshWorkloads(generation: generation, session: session)
        async let freshness: Void = monitorFreshness(generation: generation)
        _ = await (system, apps, workloads, freshness)
    }

    func setSleeping(_ sleeping: Bool) {
        isSleeping = sleeping
        samplingGeneration &+= 1
        if sleeping {
            alertEngine.reset(endedAt: historyBuffer.samples.last?.date)
            historyBuffer.breakSegment()
            historySamples = historyBuffer.samples
            alertEvents = Array(alertEngine.events.reversed())
            activeAlertKinds = alertEngine.activeKinds
        }
        expireReadings(system: true, apps: true, workloads: true)
    }

    private static let monitorSettingsKey = "macpulse.monitorSettings.v1"

    private static func loadMonitorSettings() -> MonitorSettings? {
        guard let data = UserDefaults.standard.data(forKey: monitorSettingsKey) else { return nil }
        return try? JSONDecoder().decode(MonitorSettings.self, from: data)
    }

    private func persistMonitorSettings() {
        if let data = try? JSONEncoder().encode(monitorSettings) {
            UserDefaults.standard.set(data, forKey: Self.monitorSettingsKey)
        }
    }

    private func refreshSystem(generation: UInt64, session: UUID) async {
        while canPublish(generation) {
            let started = clock.now
            guard let system = try? await systemSampler.sample(generation: session),
                  canPublish(generation) else { return }
            // Freshness is measured from completion: a slow scan must not be
            // published already overdue.
            let finished = clock.now
            systemCapturedAt = finished
            snapshot = OverviewSnapshot(
                system: system, reference: reference, apps: snapshot?.apps,
                appsSampledAt: snapshot?.appsSampledAt,
                workloads: snapshot?.workloads,
                workloadsSampledAt: snapshot?.workloadsSampledAt
            )
            ingestHistory(system: system, instant: finished)
            expireOverdueReadings()
            guard await waitForNextTick(after: started) else { return }
        }
    }

    /// Ghi mẫu hệ thống vào ring buffer và đánh giá đợt tải trên cùng nhịp.
    /// Contributor lấy từ workload snapshot mới nhất đã có.
    private func ingestHistory(system: SystemReadings, instant: ContinuousClock.Instant) {
        let cpuBusy = system.totalCPU.hasFreshValue ? system.totalCPU.value : nil
        let pressure = system.pressure.hasFreshValue ? system.pressure.value : nil
        let swap = system.swapUsed.hasFreshValue ? system.swapUsed.value : nil
        let memoryUsed = system.memoryUsed.hasFreshValue ? system.memoryUsed.value : nil
        let previousWorkloads = historyBuffer.workloadPoints(
            near: system.sampledAt.addingTimeInterval(-60)
        )
        _ = historyBuffer.append(
            instant: instant,
            date: system.sampledAt,
            cpuBusy: cpuBusy,
            pressure: pressure,
            memoryUsedBytes: memoryUsed,
            swapUsedBytes: swap,
            workloads: snapshot?.workloads,
            window: monitorSettings.historyWindow,
            maximumGap: monitorSettings.alertSettings.maximumSampleGap
        )
        historySamples = historyBuffer.samples

        let output = alertEngine.evaluate(
            AlertEngineInput(
                instant: instant,
                date: system.sampledAt,
                cpuBusy: cpuBusy,
                pressure: pressure,
                workloads: snapshot?.workloads,
                previousWorkloads: previousWorkloads
            ),
            settings: monitorSettings.alertSettings
        )
        alertEvents = output.events
        activeAlertKinds = output.activeKinds
        if monitorSettings.macOSNotificationsEnabled {
            for event in output.newlyTriggered where event.level == .critical {
                AlertNotifier.shared.post(event)
            }
        }
    }

    private func refreshApps(generation: UInt64, session: UUID) async {
        while canPublish(generation) {
            let started = clock.now
            let entries = catalog.currentApps()
            let metadata = entries.map { $0.metadata }
            guard let sampledApps = try? await engine.sample(apps: metadata, generation: session),
                  canPublish(generation) else { return }

            // Discard rows whose original AppKit instance exited during the read.
            let livePIDs = Set(entries.lazy.filter { !$0.application.isTerminated }.map { $0.metadata.pid })
            let apps = sampledApps.filter { livePIDs.contains($0.pid) }
            let finished = clock.now
            let sampledAt = Date()
            appsCapturedAt = finished
            snapshot = OverviewSnapshot(
                system: snapshot?.system, reference: reference, apps: apps,
                appsSampledAt: sampledAt,
                workloads: snapshot?.workloads,
                workloadsSampledAt: snapshot?.workloadsSampledAt
            )
            if let selectedAppID, !apps.contains(where: { app in
                app.id == selectedAppID ||
                    (app.pid == selectedAppID.pid && app.id.startTimeTicks == nil &&
                        app.bundleIdentifier == selectedAppID.bundleIdentifier)
            }) {
                self.selectedAppID = nil
            }
            expireOverdueReadings()
            guard await waitForNextTick(after: started) else { return }
        }
    }

    private func refreshWorkloads(generation: UInt64, session: UUID) async {
        while canPublish(generation) {
            let started = clock.now
            let entries = catalog.currentApps()
            let metadata = entries.map { $0.metadata }
            guard let workloads = try? await workloadEngine.sample(
                apps: metadata, generation: session
            ), canPublish(generation) else { return }

            let finished = clock.now
            workloadsCapturedAt = finished
            snapshot = OverviewSnapshot(
                system: snapshot?.system, reference: reference, apps: snapshot?.apps,
                appsSampledAt: snapshot?.appsSampledAt,
                workloads: workloads, workloadsSampledAt: Date()
            )
            expireOverdueReadings()
            guard await waitForNextTick(after: started) else { return }
        }
    }

    private func monitorFreshness(generation: UInt64) async {
        while canPublish(generation) {
            expireOverdueReadings()
            do {
                try await clock.sleep(for: .seconds(1))
            } catch {
                return
            }
        }
    }

    private func expireOverdueReadings() {
        let now = clock.now
        let threshold = FreshnessPolicy.staleThreshold(refreshInterval: refreshInterval)
        let systemExpired = FreshnessPolicy.isOverdue(
            capturedAt: systemCapturedAt, now: now, threshold: threshold
        )
        let appsExpired = FreshnessPolicy.isOverdue(
            capturedAt: appsCapturedAt, now: now, threshold: threshold
        )
        let workloadsExpired = FreshnessPolicy.isOverdue(
            capturedAt: workloadsCapturedAt, now: now, threshold: threshold
        )
        if systemExpired {
            // Mất mẫu hệ thống: đứt đoạn lịch sử và làm hỏng cửa sổ cảnh báo.
            historyBuffer.breakSegment()
            alertEngine.invalidateRuns()
            historySamples = historyBuffer.samples
        }
        expireReadings(system: systemExpired, apps: appsExpired, workloads: workloadsExpired)
    }

    private func expireReadings(system expireSystem: Bool, apps expireApps: Bool, workloads expireWorkloads: Bool) {
        guard expireSystem || expireApps || expireWorkloads, let snapshot else { return }

        var system = snapshot.system
        if expireSystem, let readings = system {
            system = SystemReadings(
                sampledAt: readings.sampledAt, totalCPU: readings.totalCPU.markingStale(),
                pressure: readings.pressure.markingStale(),
                memoryUsed: readings.memoryUsed.markingStale(),
                swapUsed: readings.swapUsed.markingStale()
            )
        }

        let workloads: WorkloadSnapshot?
        if expireWorkloads, let readings = snapshot.workloads {
            workloads = readings.markingStale()
        } else {
            workloads = snapshot.workloads
        }

        self.snapshot = OverviewSnapshot(
            system: system, reference: reference,
            apps: expireApps ? snapshot.apps?.map { $0.markingStale() } : snapshot.apps,
            appsSampledAt: snapshot.appsSampledAt,
            workloads: workloads,
            workloadsSampledAt: snapshot.workloadsSampledAt
        )
        if expireSystem { systemCapturedAt = nil }
        if expireApps { appsCapturedAt = nil }
        if expireWorkloads { workloadsCapturedAt = nil }
    }

    private func canPublish(_ generation: UInt64) -> Bool {
        !Task.isCancelled && !isSleeping && generation == samplingGeneration
    }

    /// Bỏ qua các tick đã trôi qua khi lượt trước chạy quá lâu; không xếp hàng.
    private func waitForNextTick(after started: ContinuousClock.Instant) async -> Bool {
        let nextTick = started + refreshInterval
        let now = clock.now
        let deadline = nextTick > now ? nextTick : now + refreshInterval
        do {
            try await clock.sleep(until: deadline, tolerance: nil)
            return true
        } catch {
            return false
        }
    }

    func select(_ id: AppInstanceID) {
        selectedAppID = id
    }

    #if DEBUG
    static func preview(
        snapshot: OverviewSnapshot,
        forceQuit: ForceQuitService = .live,
        historySamples: [HistorySample] = [],
        alertEvents: [AlertEvent] = [],
        monitorSettings: MonitorSettings? = nil
    ) -> OverviewModel {
        let model = OverviewModel(forceQuit: forceQuit, monitorSettings: monitorSettings)
        model.snapshot = snapshot
        model.historySamples = historySamples
        model.alertEvents = alertEvents
        model.activeAlertKinds = Set(alertEvents.filter(\.isOpen).map(\.kind))
        return model
    }
    #endif
}
