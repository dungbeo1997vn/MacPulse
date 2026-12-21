import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class OverviewModel {
    private(set) var samplingGeneration: UInt64 = 0
    private(set) var isSleeping = false
    private(set) var snapshot: OverviewSnapshot?
    var selectedAppID: AppInstanceID?
    var section: AppSection = .overview {
        didSet {
            // Rời Alerts/Settings về Overview/Workloads: khởi động lại vòng mẫu
            // ngay thay vì chờ hết nhịp thưa 10 giây của workload scan.
            let wasSlow = oldValue == .alerts || oldValue == .settings
            let isSlow = isSlowWorkloadSection
            if wasSlow && !isSlow {
                samplingGeneration &+= 1
            }
        }
    }
    let forceQuit: ForceQuitService

    /// Cài đặt giám sát lưu cục bộ. Đổi sampling interval có hiệu lực từ nhịp kế.
    var monitorSettings: MonitorSettings {
        didSet { persistMonitorSettings() }
    }
    private(set) var historySamples: [HistorySample] = []
    /// Đợt đã kích hoạt, mới nhất trước.
    private(set) var alertEvents: [AlertEvent] = []
    private(set) var activeAlertKinds: Set<AlertKind> = []
    /// Các app đủ điều kiện Force Quit, tính một lần mỗi lần publish snapshot
    /// để body của từng dòng không phải gọi eligibility (syscall) mỗi lần render.
    private(set) var forceQuitEligibleIDs: Set<AppInstanceID> = []
    /// Cửa sổ đang ở background (thu nhỏ/không active): giãn nhịp quét xuống 10 giây.
    private(set) var isBackgrounded = false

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
    private var cachedCatalogEntries: [(application: NSRunningApplication, metadata: RunningAppMetadata)] = []
    private var catalogFetchedAt: ContinuousClock.Instant?

    private var refreshInterval: Duration {
        monitorSettings.samplingInterval
    }

    /// Nhịp hiệu lực: ở background giãn tối thiểu 10 giây để app thật nhẹ khi không nhìn.
    private var effectiveInterval: Duration {
        isBackgrounded ? max(refreshInterval, .seconds(10)) : refreshInterval
    }

    private var isSlowWorkloadSection: Bool {
        section == .alerts || section == .settings
    }

    /// Nhịp quét workload: ở Alerts/Settings giãn tối thiểu 10 giây vì không
    /// cần snapshot dày ở hai màn này (vẫn dưới gap CPU tối đa 15 giây).
    private var workloadInterval: Duration {
        isSlowWorkloadSection ? max(effectiveInterval, .seconds(10)) : effectiveInterval
    }

    /// Ngưỡng stale riêng cho workloads, suy từ nhịp quét thực của nó. Dùng
    /// chung ngưỡng của nhịp chung (6 giây ở nhịp 2 giây) sẽ khiến workloads
    /// bị đánh dấu stale mỗi chu kỳ 10 giây ở Alerts/Settings.
    private var workloadStaleThreshold: Duration {
        FreshnessPolicy.staleThreshold(refreshInterval: workloadInterval)
    }

    /// Đánh dấu cửa sổ không còn ở foreground. Trở lại foreground thì khởi động
    /// lại các vòng lấy mẫu ngay thay vì chờ hết nhịp nền.
    func setBackgrounded(_ value: Bool) {
        guard value != isBackgrounded else { return }
        isBackgrounded = value
        if !value {
            samplingGeneration &+= 1
        }
    }

    /// Danh sách app GUI dùng chung cho apps + workloads loop trong cùng một nhịp:
    /// hai loop khởi động đồng thời nên lần gọi thứ hai tái sử dụng kết quả vừa lấy.
    private func catalogEntries() -> [(application: NSRunningApplication, metadata: RunningAppMetadata)] {
        let now = clock.now
        if let catalogFetchedAt, now - catalogFetchedAt < refreshInterval {
            return cachedCatalogEntries
        }
        let entries = catalog.currentApps()
        cachedCatalogEntries = entries
        catalogFetchedAt = now
        return entries
    }

    private func refreshForceQuitEligibility(apps: [AppUsage]) {
        forceQuitEligibleIDs = Set(
            apps.lazy
                .filter { self.forceQuit.eligibility(for: $0).isAllowed }
                .map(\.id)
        )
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
            let entries = catalogEntries()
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
            refreshForceQuitEligibility(apps: apps)
            expireOverdueReadings()
            guard await waitForNextTick(after: started) else { return }
        }
    }

    private func refreshWorkloads(generation: UInt64, session: UUID) async {
        while canPublish(generation) {
            let started = clock.now
            let entries = catalogEntries()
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
            guard await waitForNextTick(after: started, interval: workloadInterval) else { return }
        }
    }

    private func monitorFreshness(generation: UInt64) async {
        while canPublish(generation) {
            expireOverdueReadings()
            do {
                try await clock.sleep(for: freshnessSleepDuration())
            } catch {
                return
            }
        }
    }

    /// Ngủ tới mốc hết hạn gần nhất (kẹp 0,25–5 giây) thay vì polling mỗi giây.
    private func freshnessSleepDuration() -> Duration {
        let now = clock.now
        let threshold = FreshnessPolicy.staleThreshold(refreshInterval: effectiveInterval)
        var remaining: Duration?
        let sources: [(ContinuousClock.Instant?, Duration)] = [
            (systemCapturedAt, threshold),
            (appsCapturedAt, threshold),
            (workloadsCapturedAt, workloadStaleThreshold),
        ]
        for (capturedAt, sourceThreshold) in sources {
            guard let capturedAt else { continue }
            let value = capturedAt + sourceThreshold - now
            remaining = remaining.map { min($0, value) } ?? value
        }
        guard let remaining else { return .seconds(1) }
        if remaining <= .zero { return .milliseconds(250) }
        return min(remaining, .seconds(5))
    }

    private func expireOverdueReadings() {
        let now = clock.now
        let threshold = FreshnessPolicy.staleThreshold(refreshInterval: effectiveInterval)
        let systemExpired = FreshnessPolicy.isOverdue(
            capturedAt: systemCapturedAt, now: now, threshold: threshold
        )
        let appsExpired = FreshnessPolicy.isOverdue(
            capturedAt: appsCapturedAt, now: now, threshold: threshold
        )
        let workloadsExpired = FreshnessPolicy.isOverdue(
            capturedAt: workloadsCapturedAt, now: now, threshold: workloadStaleThreshold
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
    private func waitForNextTick(
        after started: ContinuousClock.Instant,
        interval: Duration? = nil
    ) async -> Bool {
        let interval = interval ?? effectiveInterval
        let nextTick = started + interval
        let now = clock.now
        let deadline = nextTick > now ? nextTick : now + interval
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
        if let apps = snapshot.apps {
            model.refreshForceQuitEligibility(apps: apps)
        }
        model.historySamples = historySamples
        model.alertEvents = alertEvents
        model.activeAlertKinds = Set(alertEvents.filter(\.isOpen).map(\.kind))
        return model
    }
    #endif
}
