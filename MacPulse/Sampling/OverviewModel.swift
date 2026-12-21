import Foundation
import Observation

@MainActor
@Observable
final class OverviewModel {
    private(set) var samplingGeneration: UInt64 = 0
    private(set) var isSleeping = false
    private(set) var snapshot: OverviewSnapshot?
    var selectedAppID: AppInstanceID?

    private let systemSampler = SystemSampler()
    private let engine = OverviewEngine()
    private let catalog = RunningApplicationCatalog()
    private let reference = SystemReference.current
    private let refreshInterval: Duration
    private let clock = ContinuousClock()
    private var systemCapturedAt: ContinuousClock.Instant?
    private var appsCapturedAt: ContinuousClock.Instant?

    init(refreshInterval: Duration = .seconds(2)) {
        self.refreshInterval = refreshInterval
    }

    /// Independent tasks publish into one Overview snapshot on the MainActor.
    func run(generation: UInt64) async {
        guard canPublish(generation) else { return }
        let session = UUID()
        async let system: Void = refreshSystem(generation: generation, session: session)
        async let apps: Void = refreshApps(generation: generation, session: session)
        async let freshness: Void = monitorFreshness(generation: generation)
        _ = await (system, apps, freshness)
    }

    func setSleeping(_ sleeping: Bool) {
        isSleeping = sleeping
        samplingGeneration &+= 1
        expireReadings(system: true, apps: true)
    }

    private func refreshSystem(generation: UInt64, session: UUID) async {
        while canPublish(generation) {
            let started = clock.now
            guard let system = try? await systemSampler.sample(generation: session),
                  canPublish(generation) else { return }
            systemCapturedAt = started
            snapshot = OverviewSnapshot(
                system: system, reference: reference, apps: snapshot?.apps,
                appsSampledAt: snapshot?.appsSampledAt
            )
            expireOverdueReadings()
            guard await waitForNextTick(after: started) else { return }
        }
    }

    private func refreshApps(generation: UInt64, session: UUID) async {
        while canPublish(generation) {
            let started = clock.now
            let sampledAt = Date()
            let entries = catalog.currentApps()
            let metadata = entries.map { $0.metadata }
            guard let sampledApps = try? await engine.sample(apps: metadata, generation: session),
                  canPublish(generation) else { return }

            // Discard rows whose original AppKit instance exited during the read.
            let livePIDs = Set(entries.lazy.filter { !$0.application.isTerminated }.map { $0.metadata.pid })
            let apps = sampledApps.filter { livePIDs.contains($0.pid) }
            appsCapturedAt = started
            snapshot = OverviewSnapshot(
                system: snapshot?.system, reference: reference, apps: apps, appsSampledAt: sampledAt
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
        let threshold = refreshInterval + refreshInterval + refreshInterval
        let systemExpired = systemCapturedAt.map { now - $0 >= threshold } ?? false
        let appsExpired = appsCapturedAt.map { now - $0 >= threshold } ?? false
        expireReadings(system: systemExpired, apps: appsExpired)
    }

    private func expireReadings(system expireSystem: Bool, apps expireApps: Bool) {
        guard expireSystem || expireApps, let snapshot else { return }

        var system = snapshot.system
        if expireSystem, let readings = system {
            system = SystemReadings(
                sampledAt: readings.sampledAt, totalCPU: readings.totalCPU.markingStale(),
                pressure: readings.pressure.markingStale(), swapUsed: readings.swapUsed.markingStale()
            )
        }

        self.snapshot = OverviewSnapshot(
            system: system, reference: reference,
            apps: expireApps ? snapshot.apps?.map { $0.markingStale() } : snapshot.apps,
            appsSampledAt: snapshot.appsSampledAt
        )
        if expireSystem { systemCapturedAt = nil }
        if expireApps { appsCapturedAt = nil }
    }

    private func canPublish(_ generation: UInt64) -> Bool {
        !Task.isCancelled && !isSleeping && generation == samplingGeneration
    }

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
    static func preview(snapshot: OverviewSnapshot) -> OverviewModel {
        let model = OverviewModel()
        model.snapshot = snapshot
        return model
    }
    #endif
}
