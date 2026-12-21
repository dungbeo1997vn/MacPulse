import Darwin
import Foundation

/// Actor quét tiến trình và dựng workload snapshot.
///
/// Một lượt quét:
/// 1. Đọc metadata tối thiểu của các tiến trình (libproc).
/// 2. Gán bundle identity của app GUI từ AppKit (không đọc file app).
/// 3. Phân nhóm bằng `WorkloadAttributor` (mỗi tiến trình một primary group).
/// 4. Chỉ đọc CPU/footprint (`proc_pid_rusage`) cho các tiến trình đã được gán,
///    sau đó xác minh lại danh tính PID để bỏ kết quả không nhất quán.
///
/// Baseline CPU giữ theo `ProcessIdentity` (PID + start time), nên PID reuse
/// không kế thừa delta cũ.
actor WorkloadEngine {
    private let treeReader = ProcessTreeReader()
    private let usageReader = ProcessUsageReader()
    private let nanosecondsPerTick: Double?
    private var generation: UUID?
    private var previous: [ProcessIdentity: ProcessCPUMath.TickSample] = [:]

    init() {
        var timebase = mach_timebase_info_data_t()
        if mach_timebase_info(&timebase) == KERN_SUCCESS {
            nanosecondsPerTick = ProcessCPUMath.nanosecondsPerTick(from: timebase)
        } else {
            nanosecondsPerTick = nil
        }
    }

    func sample(apps: [RunningAppMetadata], generation: UUID) throws -> WorkloadSnapshot {
        try Task.checkCancellation()
        if self.generation != generation {
            self.generation = generation
            previous.removeAll()
        }

        var observations = treeReader.scan()
        enrich(&observations, with: apps)

        let observationsByIdentity = Dictionary(
            observations.map { ($0.identity, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let attributions = WorkloadAttributor.attribute(
            observations: observations,
            currentUserID: getuid()
        )

        var includedAttributions: [ProcessIdentity: ProcessAttribution] = [:]
        var includedObservations: [ProcessIdentity: ProcessObservation] = [:]
        var readings: [ProcessIdentity: ProcessProcessReadings] = [:]
        var nextPrevious: [ProcessIdentity: ProcessCPUMath.TickSample] = [:]
        let clock = ContinuousClock()

        let identities = attributions.keys.sorted { left, right in
            if left.pid != right.pid { return left.pid < right.pid }
            return left.startTimeMicros < right.startTimeMicros
        }

        for identity in identities {
            try Task.checkCancellation()
            guard let observation = observationsByIdentity[identity],
                  let attribution = attributions[identity] else { continue }

            let cpuUnavailable: (MetricUnavailableReason) -> MetricReading<Double> = { reason in
                .unavailable(reason, unit: OverviewEngine.cpuUnit, source: ProcessUsageReader.source)
            }
            let footprintUnavailable: (MetricUnavailableReason) -> MetricReading<UInt64> = { reason in
                .unavailable(reason, unit: "bytes", source: ProcessUsageReader.source)
            }

            switch usageReader.read(pid: observation.pid) {
            case .failure(let reason):
                // Bỏ thành viên đã thoát/đổi instance trong lúc đọc; chỉ giữ
                // process còn sống nhưng thiếu metric (ví dụ bị từ chối quyền).
                guard ProcessTreeReader.identity(pid: observation.pid) == identity else { continue }
                includedAttributions[identity] = attribution
                includedObservations[identity] = observation
                readings[identity] = ProcessProcessReadings(
                    cpu: cpuUnavailable(reason),
                    footprint: footprintUnavailable(reason)
                )

            case .success(let sample):
                // Xác minh PID vẫn là cùng instance sau khi đọc rusage.
                // Nếu không, bỏ phần không nhất quán; tick sau sẽ quét lại.
                guard let currentIdentity = ProcessTreeReader.identity(pid: observation.pid),
                      currentIdentity == identity else { continue }

                let current = ProcessCPUMath.TickSample(
                    userTicks: sample.userTicks,
                    systemTicks: sample.systemTicks,
                    instant: clock.now
                )
                let cpu: MetricReading<Double>
                if let nanosecondsPerTick,
                   let baseline = previous[identity],
                   let percent = ProcessCPUMath.percent(
                       previous: baseline,
                       current: current,
                       nanosecondsPerTick: nanosecondsPerTick
                   ) {
                    cpu = .available(
                        percent,
                        unit: OverviewEngine.cpuUnit,
                        source: ProcessUsageReader.source,
                        capturedAt: sample.capturedAt
                    )
                } else if nanosecondsPerTick == nil {
                    cpu = cpuUnavailable(.readFailed)
                } else {
                    cpu = cpuUnavailable(.warmingUp)
                }

                includedAttributions[identity] = attribution
                includedObservations[identity] = observation
                readings[identity] = ProcessProcessReadings(
                    cpu: cpu,
                    footprint: .available(
                        sample.footprintBytes,
                        unit: "bytes",
                        source: ProcessUsageReader.source,
                        capturedAt: sample.capturedAt
                    )
                )
                nextPrevious[identity] = current
            }
        }

        previous = nextPrevious
        let finishedAt = Date()
        return WorkloadAggregator.build(
            attributions: includedAttributions,
            observations: includedObservations,
            readings: readings,
            capturedAt: finishedAt
        )
    }

    /// Gắn bundle ID/path của app GUI vào observation tương ứng.
    /// Chỉ nhận khi tên executable khớp (nếu cả hai phía đều có), tránh gán
    /// nhầm bundle của PID cũ cho tiến trình mới sau PID reuse.
    private func enrich(
        _ observations: inout [ProcessObservation],
        with apps: [RunningAppMetadata]
    ) {
        var appsByPID: [Int32: RunningAppMetadata] = [:]
        for app in apps where appsByPID[app.pid] == nil {
            appsByPID[app.pid] = app
        }

        for index in observations.indices {
            let observation = observations[index]
            guard let app = appsByPID[observation.pid] else { continue }
            if let appExecutable = app.executableName,
               let scannedExecutable = observation.executableName,
               appExecutable != scannedExecutable {
                continue
            }
            observations[index].bundleIdentifier = app.bundleIdentifier
            observations[index].bundlePath = app.bundlePath
        }
    }
}
