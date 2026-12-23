import Darwin
import Foundation

/// Kết quả một lượt quét tiến trình dùng chung cho Running applications và Workloads.
struct ProcessSample: Sendable {
    let apps: [AppUsage]
    /// Chỉ có khi lượt quét này tính cả workload snapshot; nil khi chỉ cần app totals.
    let workloads: WorkloadSnapshot?
}

/// Actor quét tiến trình và dựng app totals + workload snapshot.
///
/// Một lượt quét:
/// 1. Đọc metadata tối thiểu của các tiến trình (libproc).
/// 2. Gắn bundle identity của app GUI từ AppKit (không đọc file app).
/// 3. Gán mỗi tiến trình về tối đa một app sở hữu (main + helper/con/runtime).
/// 4. Phân nhóm workload bằng `WorkloadAttributor` khi cần cập nhật Workloads.
/// 5. Đọc CPU/footprint (`proc_pid_rusage`) cho union các tiến trình cần dùng,
///    sau đó xác minh lại danh tính PID để bỏ kết quả không nhất quán.
///
/// Baseline CPU giữ theo `ProcessIdentity` (PID + start time), nên PID reuse
/// không kế thừa delta cũ. Khi bỏ qua nhịp workload, baseline của tiến trình
/// workload-only vẫn được giữ theo identity còn sống để lượt sau có delta.
actor WorkloadEngine {
    private let treeReader = ProcessTreeReader()
    private let usageReader = ProcessUsageReader()
    private let nanosecondsPerTick: Double?
    private var generation: UUID?
    private var previous: [ProcessIdentity: ProcessCPUMath.TickSample] = [:]
    /// `ri_proc_start_abstime` đã ghi nhận theo identity để phát hiện PID reuse
    /// mà không cần thêm một lần `proc_pidinfo` cho mỗi tiến trình.
    private var rusageStartTicksByIdentity: [ProcessIdentity: UInt64] = [:]

    init() {
        var timebase = mach_timebase_info_data_t()
        if mach_timebase_info(&timebase) == KERN_SUCCESS {
            nanosecondsPerTick = ProcessCPUMath.nanosecondsPerTick(from: timebase)
        } else {
            nanosecondsPerTick = nil
        }
    }

    func sample(
        apps: [RunningAppMetadata],
        generation: UUID,
        includeWorkloads: Bool
    ) throws -> ProcessSample {
        try Task.checkCancellation()
        if self.generation != generation {
            self.generation = generation
            previous.removeAll()
            rusageStartTicksByIdentity.removeAll()
        }

        var observations = treeReader.scan()
        enrich(&observations, with: apps)

        let observationsByIdentity = Dictionary(
            observations.map { ($0.identity, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let ownership = AppOwnershipResolver.resolve(
            observations: observations,
            apps: apps,
            currentUserID: getuid()
        )
        let attributions: [ProcessIdentity: ProcessAttribution] = includeWorkloads
            ? WorkloadAttributor.attribute(observations: observations, currentUserID: getuid())
            : [:]

        var readIdentitySet = Set(ownership.ownerPIDByIdentity.keys)
        if includeWorkloads {
            readIdentitySet.formUnion(attributions.keys)
        }
        let identities = readIdentitySet.sorted { left, right in
            if left.pid != right.pid { return left.pid < right.pid }
            return left.startTimeMicros < right.startTimeMicros
        }

        let cpuUnavailable: (MetricUnavailableReason) -> MetricReading<Double> = { reason in
            .unavailable(reason, unit: OverviewEngine.cpuUnit, source: ProcessUsageReader.source)
        }
        let footprintUnavailable: (MetricUnavailableReason) -> MetricReading<UInt64> = { reason in
            .unavailable(reason, unit: "bytes", source: ProcessUsageReader.source)
        }

        // Giữ baseline của tiến trình workload-only khi lượt này bỏ qua workload.
        var nextPrevious = previous.filter { observationsByIdentity[$0.key] != nil }
        var nextStartTicks = rusageStartTicksByIdentity.filter {
            observationsByIdentity[$0.key] != nil
        }
        var readings: [ProcessIdentity: ProcessProcessReadings] = [:]
        var validatedIdentities = Set<ProcessIdentity>()
        var sampleStartTicks: [ProcessIdentity: UInt64] = [:]
        let clock = ContinuousClock()

        for identity in identities {
            try Task.checkCancellation()
            guard let observation = observationsByIdentity[identity] else { continue }

            switch usageReader.read(pid: observation.pid) {
            case .failure(let reason):
                // Bỏ thành viên đã thoát/đổi instance trong lúc đọc; chỉ giữ
                // process còn sống nhưng thiếu metric (ví dụ bị từ chối quyền).
                // Nhánh lỗi hiếm nên giữ kiểm tra BSD trực tiếp tại đây.
                guard ProcessTreeReader.identity(pid: observation.pid) == identity else {
                    nextPrevious.removeValue(forKey: identity)
                    nextStartTicks.removeValue(forKey: identity)
                    continue
                }
                readings[identity] = ProcessProcessReadings(
                    cpu: cpuUnavailable(reason),
                    footprint: footprintUnavailable(reason)
                )
                nextPrevious.removeValue(forKey: identity)
                validatedIdentities.insert(identity)

            case .success(let sample):
                // Xác minh cùng instance qua `ri_proc_start_abstime` đã ghi nhận
                // từ rusage của các lượt trước, thay cho một lần proc_pidinfo nữa.
                // Lượt đầu thấy identity chưa có mốc để so nên vẫn kiểm tra BSD
                // trực tiếp (chặn PID reuse giữa scan() và đọc rusage); khi rusage
                // không trả start ticks thì cũng kiểm tra BSD như cũ.
                if let startTicks = sample.startTimeTicks {
                    if let recorded = nextStartTicks[identity] {
                        guard recorded == startTicks else {
                            nextPrevious.removeValue(forKey: identity)
                            nextStartTicks.removeValue(forKey: identity)
                            continue
                        }
                    } else {
                        guard ProcessTreeReader.identity(pid: observation.pid) == identity else {
                            nextPrevious.removeValue(forKey: identity)
                            continue
                        }
                    }
                    nextStartTicks[identity] = startTicks
                    sampleStartTicks[identity] = startTicks
                } else {
                    guard ProcessTreeReader.identity(pid: observation.pid) == identity else {
                        nextPrevious.removeValue(forKey: identity)
                        continue
                    }
                }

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
                validatedIdentities.insert(identity)
            }
        }

        previous = nextPrevious
        rusageStartTicksByIdentity = nextStartTicks
        let finishedAt = Date()

        let appRows = makeAppRows(
            apps: apps,
            ownership: ownership,
            readings: readings,
            sampleStartTicks: sampleStartTicks,
            capturedAt: finishedAt
        )

        var workloadSnapshot: WorkloadSnapshot?
        if includeWorkloads {
            var includedAttributions: [ProcessIdentity: ProcessAttribution] = [:]
            var includedObservations: [ProcessIdentity: ProcessObservation] = [:]
            for (identity, attribution) in attributions
            where validatedIdentities.contains(identity) {
                guard let observation = observationsByIdentity[identity],
                      readings[identity] != nil else { continue }
                includedAttributions[identity] = attribution
                includedObservations[identity] = observation
            }
            workloadSnapshot = WorkloadAggregator.build(
                attributions: includedAttributions,
                observations: includedObservations,
                readings: readings,
                capturedAt: finishedAt
            )
        }

        return ProcessSample(apps: appRows, workloads: workloadSnapshot)
    }

    private func makeAppRows(
        apps: [RunningAppMetadata],
        ownership: AppOwnershipResolution,
        readings: [ProcessIdentity: ProcessProcessReadings],
        sampleStartTicks: [ProcessIdentity: UInt64],
        capturedAt: Date
    ) -> [AppUsage] {
        var memberIdentitiesByAppPID: [Int32: [ProcessIdentity]] = [:]
        for (identity, ownerPID) in ownership.ownerPIDByIdentity {
            memberIdentitiesByAppPID[ownerPID, default: []].append(identity)
        }

        var rows: [AppUsage] = []
        var seenPIDs = Set<Int32>()
        for app in apps where seenPIDs.insert(app.pid).inserted {
            let mainIdentity = ownership.mainIdentityByAppPID[app.pid]
            let memberIdentities = (memberIdentitiesByAppPID[app.pid] ?? []).sorted {
                if $0.pid != $1.pid { return $0.pid < $1.pid }
                return $0.startTimeMicros < $1.startTimeMicros
            }
            let memberReadings = memberIdentities.compactMap { readings[$0] }
            let mainStartTicks = mainIdentity.flatMap { sampleStartTicks[$0] }
            rows.append(AppUsageAggregator.makeAppUsage(
                app: app,
                mainStartTicks: mainStartTicks,
                members: memberReadings,
                capturedAt: capturedAt
            ))
        }
        return rows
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
            guard let app = appsByPID[observation.pid],
                  AppOwnershipResolver.matches(app: app, observation: observation) else { continue }
            observations[index].bundleIdentifier = app.bundleIdentifier
            observations[index].bundlePath = app.bundlePath
        }
    }
}
