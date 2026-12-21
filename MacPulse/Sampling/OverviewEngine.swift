import Darwin
import Foundation

/// System queries have their own actor so a process scan cannot delay them.
actor SystemSampler {
    private var generation: UUID?
    private var cpu = HostCPUSampler()
    private let memory = SystemMemoryReader()

    func sample(generation: UUID) throws -> SystemReadings {
        try Task.checkCancellation()
        if self.generation != generation {
            self.generation = generation
            cpu = HostCPUSampler()
        }
        let capturedAt = Date()
        return SystemReadings(
            sampledAt: capturedAt,
            totalCPU: cpu.next(at: capturedAt),
            pressure: memory.pressure(),
            memoryUsed: memory.usedBytes(),
            swapUsed: memory.swapUsed()
        )
    }
}

/// Holds CPU baselines for exactly the previous successful process scan.
actor OverviewEngine {
    static let cpuUnit = "% (100% = 1 logical core)"

    private let reader = ProcessUsageReader()
    private let nanosecondsPerTick: Double?
    private var generation: UUID?
    private var previous: [AppInstanceID: ProcessCPUMath.TickSample] = [:]

    init() {
        var timebase = mach_timebase_info_data_t()
        if mach_timebase_info(&timebase) == KERN_SUCCESS, timebase.numer > 0, timebase.denom > 0 {
            nanosecondsPerTick = Double(timebase.numer) / Double(timebase.denom)
        } else {
            nanosecondsPerTick = nil
        }
    }

    func sample(apps: [RunningAppMetadata], generation: UUID) throws -> [AppUsage] {
        try Task.checkCancellation()
        if self.generation != generation {
            self.generation = generation
            previous.removeAll()
        }

        var current: [AppInstanceID: ProcessCPUMath.TickSample] = [:]
        var rows: [AppUsage] = []
        var seenPIDs = Set<Int32>()
        let clock = ContinuousClock()
        for app in apps where seenPIDs.insert(app.pid).inserted {
            try Task.checkCancellation()
            switch reader.read(pid: app.pid) {
            case .success(let sample):
                let id = instanceID(for: app, start: sample.startTimeTicks)
                let footprint = MetricReading.available(
                    sample.footprintBytes, unit: "bytes",
                    source: ProcessUsageReader.source, capturedAt: sample.capturedAt
                )
                let cpu: MetricReading<Double>
                if sample.startTimeTicks != nil {
                    let ticks = ProcessCPUMath.TickSample(
                        userTicks: sample.userTicks,
                        systemTicks: sample.systemTicks,
                        instant: clock.now
                    )
                    cpu = cpuReading(
                        ticks,
                        capturedAt: sample.capturedAt,
                        previous: previous[id]
                    )
                    current[id] = ticks
                } else {
                    cpu = missingCPU(.invalidResponse)
                }
                rows.append(makeRow(app, id: id, cpu: cpu, footprint: footprint))
            case .failure(let reason):
                let footprint = MetricReading<UInt64>.unavailable(reason, unit: "bytes", source: ProcessUsageReader.source)
                rows.append(makeRow(app, id: instanceID(for: app, start: nil), cpu: missingCPU(reason), footprint: footprint))
            }
        }
        previous = current
        return rows
    }

    private func cpuReading(
        _ current: ProcessCPUMath.TickSample,
        capturedAt: Date,
        previous: ProcessCPUMath.TickSample?
    ) -> MetricReading<Double> {
        guard let nanosecondsPerTick else { return missingCPU(.readFailed) }
        guard let baseline = previous,
              let percent = ProcessCPUMath.percent(
                  previous: baseline,
                  current: current,
                  nanosecondsPerTick: nanosecondsPerTick
              ) else {
            return missingCPU(.warmingUp)
        }
        return .available(
            percent, unit: Self.cpuUnit, source: ProcessUsageReader.source, capturedAt: capturedAt
        )
    }

    private func missingCPU(_ reason: MetricUnavailableReason) -> MetricReading<Double> {
        .unavailable(reason, unit: Self.cpuUnit, source: ProcessUsageReader.source)
    }

    private func instanceID(for app: RunningAppMetadata, start: UInt64?) -> AppInstanceID {
        AppInstanceID(pid: app.pid, startTimeTicks: start, bundleIdentifier: app.bundleIdentifier)
    }

    private func makeRow(
        _ app: RunningAppMetadata,
        id: AppInstanceID,
        cpu: MetricReading<Double>,
        footprint: MetricReading<UInt64>
    ) -> AppUsage {
        AppUsage(
            id: id, pid: app.pid, name: app.displayName, bundleIdentifier: app.bundleIdentifier,
            executableName: app.executableName, iconPNGData: app.iconPNGData,
            cpu: cpu, footprint: footprint
        )
    }
}
