import Foundation

/// Đầu vào thuần cho một nhịp đánh giá cảnh báo. Kiểm thử replay được bằng fixture.
/// `previousWorkloads` là các point khoảng 60 giây trước (để tính thay đổi footprint).
struct AlertEngineInput: Sendable {
    let instant: ContinuousClock.Instant
    let date: Date
    let cpuBusy: Double?
    let pressure: MemoryPressure?
    let workloads: WorkloadSnapshot?
    let previousWorkloads: [WorkloadHistoryPoint]

    init(
        instant: ContinuousClock.Instant,
        date: Date,
        cpuBusy: Double?,
        pressure: MemoryPressure?,
        workloads: WorkloadSnapshot?,
        previousWorkloads: [WorkloadHistoryPoint] = []
    ) {
        self.instant = instant
        self.date = date
        self.cpuBusy = cpuBusy
        self.pressure = pressure
        self.workloads = workloads
        self.previousWorkloads = previousWorkloads
    }
}

struct AlertEngineOutput: Sendable, Equatable {
    /// Mọi đợt đã kích hoạt, mới nhất trước.
    let events: [AlertEvent]
    /// Đợt vừa được tạo ở nhịp này.
    let newlyTriggered: [AlertEvent]
    /// Loại đang ở trạng thái tải cao hoặc còn đợt mở.
    let activeKinds: Set<AlertKind>
}

/// Máy trạng thái đợt tải thuần (không I/O, không clock thật).
struct AlertEngine: Sendable {
    private struct CPUPoint: Sendable {
        let instant: ContinuousClock.Instant
        let date: Date
        let busy: Double
    }

    private struct Key: Hashable, Sendable {
        let kind: AlertKind
        let level: AlertLevel
    }

    private(set) var events: [AlertEvent] = []
    private var cpuRun: [CPUPoint] = []
    private var memoryWarningSince: ContinuousClock.Instant?
    private var memoryCriticalSince: ContinuousClock.Instant?
    private var memoryNormalSince: ContinuousClock.Instant?
    private var cpuRecoverySince: ContinuousClock.Instant?
    private var lastTriggerByKey: [Key: ContinuousClock.Instant] = [:]
    private var lastInstant: ContinuousClock.Instant?
    private var lastDate: Date?

    var activeKinds: Set<AlertKind> {
        var kinds = Set<AlertKind>()
        for event in events where event.isOpen {
            kinds.insert(event.kind)
        }
        return kinds
    }

    /// Xoá các cửa sổ điều kiện đang chạy; giữ danh sách đợt và cooldown.
    mutating func invalidateRuns() {
        cpuRun.removeAll()
        memoryWarningSince = nil
        memoryCriticalSince = nil
        memoryNormalSince = nil
        cpuRecoverySince = nil
        lastInstant = nil
    }

    /// Đóng mọi đợt đang mở (sleep/wake) và xoá cửa sổ điều kiện.
    mutating func reset(endedAt date: Date? = nil) {
        let end = date ?? lastDate
        for index in events.indices where events[index].isOpen {
            events[index].endedAt = end
        }
        invalidateRuns()
    }

    mutating func evaluate(_ input: AlertEngineInput, settings: AlertSettings) -> AlertEngineOutput {
        var newlyTriggered: [AlertEvent] = []
        lastInstant = input.instant
        lastDate = input.date

        newlyTriggered += evaluateCPU(input, settings: settings)
        newlyTriggered += evaluateMemory(input, settings: settings)

        var kinds = activeKinds
        // Điều kiện đang đạt ngưỡng cũng được coi là active ngay cả khi
        // đợt bị chặn bởi cooldown (dashboard vẫn cần banner).
        if cpuConditionMet(input, settings: settings) { kinds.insert(.cpuHigh) }
        if memoryConditionMet(input, settings: settings) { kinds.insert(.memoryPressure) }

        return AlertEngineOutput(
            events: Array(events.reversed()),
            newlyTriggered: newlyTriggered,
            activeKinds: kinds
        )
    }

    // MARK: - CPU

    private mutating func evaluateCPU(_ input: AlertEngineInput, settings: AlertSettings) -> [AlertEvent] {
        guard let busy = input.cpuBusy, busy.isFinite else {
            cpuRun.removeAll()
            cpuRecoverySince = nil
            return []
        }
        if let last = cpuRun.last, input.instant - last.instant > settings.maximumSampleGap {
            cpuRun.removeAll()
        }
        cpuRun.append(CPUPoint(instant: input.instant, date: input.date, busy: busy))
        pruneCPURun(now: input.instant, settings: settings)

        // Kích hoạt trước, đóng đợt khi hồi phục sau: nếu đóng trước, mẫu hồi
        // phục đầu tiên có thể tạo ngay một đợt mới vì trung bình cửa sổ
        // (vẫn chứa giai đoạn tải cao) chưa kịp hạ.
        var created: [AlertEvent] = []
        if settings.cpuDashboardEnabled,
           let averageIdle = averageIdle(over: settings.cpuDashboardDuration, now: input.instant),
           averageIdle <= settings.cpuIdleDashboardThreshold {
            if let event = trigger(
                kind: .cpuHigh, level: .dashboard, input: input, settings: settings,
                startedAt: windowStartDate(duration: settings.cpuDashboardDuration, now: input.instant, fallback: input.date),
                summary: "CPU busy averaged \(OverviewFormat.percent(100 - averageIdle)) (idle \(OverviewFormat.percent(averageIdle))) over \(AlertSettings.trim(settings.cpuDashboardDurationSeconds)) seconds.",
                thresholdText: settings.cpuDashboardThresholdText
            ) { created.append(event) }
        }
        if settings.cpuCriticalEnabled,
           let averageIdle = averageIdle(over: settings.cpuCriticalDuration, now: input.instant),
           averageIdle <= settings.cpuIdleCriticalThreshold {
            if let event = trigger(
                kind: .cpuHigh, level: .critical, input: input, settings: settings,
                startedAt: windowStartDate(duration: settings.cpuCriticalDuration, now: input.instant, fallback: input.date),
                summary: "CPU busy averaged \(OverviewFormat.percent(100 - averageIdle)) (idle \(OverviewFormat.percent(averageIdle))) over \(AlertSettings.trim(settings.cpuCriticalDurationSeconds)) seconds.",
                thresholdText: settings.cpuCriticalThresholdText
            ) { created.append(event) }
        }

        // Hồi phục: idle cao hơn ngưỡng trong thời gian rearm thì đóng đợt CPU.
        let idle = 100 - busy
        if idle > settings.cpuRearmIdleAbovePercent {
            if cpuRecoverySince == nil { cpuRecoverySince = input.instant }
            if let since = cpuRecoverySince, input.instant - since >= settings.rearmDuration {
                closeEpisodes(kind: .cpuHigh, endedAt: input.date)
                cpuRecoverySince = nil
            }
        } else {
            cpuRecoverySince = nil
        }
        return created
    }

    private func cpuConditionMet(_ input: AlertEngineInput, settings: AlertSettings) -> Bool {
        guard input.cpuBusy != nil else { return false }
        if settings.cpuDashboardEnabled,
           let averageIdle = averageIdle(over: settings.cpuDashboardDuration, now: input.instant),
           averageIdle <= settings.cpuIdleDashboardThreshold {
            return true
        }
        if settings.cpuCriticalEnabled,
           let averageIdle = averageIdle(over: settings.cpuCriticalDuration, now: input.instant),
           averageIdle <= settings.cpuIdleCriticalThreshold {
            return true
        }
        return false
    }

    /// Trung bình idle có trọng số thời gian trên cửa sổ, giữ giá trị mẫu
    /// cho tới mẫu kế (step). Nil khi cửa sổ chưa được phủ liên tục.
    private func averageIdle(over duration: Duration, now: ContinuousClock.Instant) -> Double? {
        guard let first = cpuRun.first, let last = cpuRun.last, last.instant == now else { return nil }
        let windowStart = now - duration
        guard first.instant <= windowStart else { return nil }

        var weightedIdleSeconds = 0.0
        var coveredSeconds = 0.0
        for index in cpuRun.indices {
            let point = cpuRun[index]
            let segmentStart = max(point.instant, windowStart)
            let segmentEnd: ContinuousClock.Instant
            if index + 1 < cpuRun.count {
                segmentEnd = cpuRun[index + 1].instant
            } else {
                segmentEnd = now
            }
            guard segmentEnd > segmentStart else { continue }
            let seconds = Self.seconds(of: segmentEnd - segmentStart)
            weightedIdleSeconds += Self.seconds(of: segmentEnd - segmentStart) * (100 - point.busy)
            coveredSeconds += seconds
        }
        let expected = Self.seconds(of: duration)
        guard coveredSeconds >= expected - 0.001 else { return nil }
        return weightedIdleSeconds / coveredSeconds
    }

    private mutating func pruneCPURun(now: ContinuousClock.Instant, settings: AlertSettings) {
        let longest = max(settings.cpuDashboardDuration, settings.cpuCriticalDuration)
        let cutoff = now - longest
        cpuRun.removeAll { $0.instant < cutoff }
    }

    // MARK: - Memory

    private mutating func evaluateMemory(_ input: AlertEngineInput, settings: AlertSettings) -> [AlertEvent] {
        guard let pressure = input.pressure else {
            memoryWarningSince = nil
            memoryCriticalSince = nil
            memoryNormalSince = nil
            return []
        }

        switch pressure {
        case .normal:
            if memoryNormalSince == nil { memoryNormalSince = input.instant }
            memoryWarningSince = nil
            memoryCriticalSince = nil
            if let since = memoryNormalSince, input.instant - since >= settings.rearmDuration {
                closeEpisodes(kind: .memoryPressure, endedAt: input.date)
                memoryNormalSince = nil
            }
        case .warning, .critical:
            memoryNormalSince = nil
            if memoryWarningSince == nil { memoryWarningSince = input.instant }
            if pressure == .critical {
                if memoryCriticalSince == nil { memoryCriticalSince = input.instant }
            } else {
                memoryCriticalSince = nil
            }
        }

        var created: [AlertEvent] = []
        if settings.memoryDashboardEnabled,
           let since = memoryWarningSince,
           input.instant - since >= settings.memoryDashboardDuration {
            if let event = trigger(
                kind: .memoryPressure, level: .dashboard, input: input, settings: settings,
                startedAt: dateAt(since, input: input),
                summary: "Memory pressure was \(pressure.rawValue) or higher for \(AlertSettings.trim(settings.memoryDashboardDurationSeconds)) seconds.",
                thresholdText: settings.memoryDashboardThresholdText
            ) { created.append(event) }
        }
        if settings.memoryCriticalEnabled,
           let since = memoryCriticalSince,
           input.instant - since >= settings.memoryCriticalDuration {
            if let event = trigger(
                kind: .memoryPressure, level: .critical, input: input, settings: settings,
                startedAt: dateAt(since, input: input),
                summary: "Memory pressure was Critical for \(AlertSettings.trim(settings.memoryCriticalDurationSeconds)) seconds.",
                thresholdText: settings.memoryCriticalThresholdText
            ) { created.append(event) }
        }
        return created
    }

    private func memoryConditionMet(_ input: AlertEngineInput, settings: AlertSettings) -> Bool {
        guard input.pressure != nil else { return false }
        if settings.memoryDashboardEnabled,
           let since = memoryWarningSince,
           input.instant - since >= settings.memoryDashboardDuration {
            return true
        }
        if settings.memoryCriticalEnabled,
           let since = memoryCriticalSince,
           input.instant - since >= settings.memoryCriticalDuration {
            return true
        }
        return false
    }

    // MARK: - Đợt

    private mutating func trigger(
        kind: AlertKind,
        level: AlertLevel,
        input: AlertEngineInput,
        settings: AlertSettings,
        startedAt: Date,
        summary: String,
        thresholdText: String
    ) -> AlertEvent? {
        let key = Key(kind: kind, level: level)
        guard !events.contains(where: { $0.kind == kind && $0.level == level && $0.isOpen }) else {
            return nil
        }
        if let lastTrigger = lastTriggerByKey[key],
           input.instant - lastTrigger < settings.cooldownDuration {
            return nil
        }
        let event = AlertEvent(
            kind: kind,
            level: level,
            startedAt: startedAt,
            triggeredAt: input.date,
            summary: summary,
            thresholdText: thresholdText,
            contributors: contributors(for: kind, input: input),
            cpuBusyAtTrigger: input.cpuBusy,
            pressureAtTrigger: input.pressure
        )
        events.append(event)
        // Giữ tối đa 100 đợt gần nhất để bộ nhớ không tăng vô hạn khi chạy lâu;
        // chỉ loại đợt đã đóng, không đụng đợt đang mở.
        while events.count > 100, let index = events.firstIndex(where: { !$0.isOpen }) {
            events.remove(at: index)
        }
        lastTriggerByKey[key] = input.instant
        return event
    }

    private mutating func closeEpisodes(kind: AlertKind, endedAt date: Date) {
        for index in events.indices where events[index].kind == kind && events[index].isOpen {
            events[index].endedAt = date
        }
    }

    private func contributors(for kind: AlertKind, input: AlertEngineInput) -> [AlertContributor] {
        guard let snapshot = input.workloads else { return [] }
        let previousByGroup = Dictionary(
            input.previousWorkloads.map { ($0.groupID, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        func make(_ usage: WorkloadUsage) -> AlertContributor {
            let footprint = usage.footprint.hasFreshValue ? usage.footprint.value : nil
            let change: Int64?
            if let footprint,
               let previous = previousByGroup[usage.id]?.footprintBytes {
                change = Int64(clamping: footprint) - Int64(clamping: previous)
            } else {
                change = nil
            }
            return AlertContributor(
                groupID: usage.id,
                title: usage.title,
                cpuPercent: usage.cpu.hasFreshValue ? usage.cpu.value : nil,
                footprintBytes: footprint,
                footprintChangeBytes: change
            )
        }

        switch kind {
        case .cpuHigh:
            return snapshot.workloads
                .filter { $0.hasMembers }
                .sorted { (lhs, rhs) in
                    let left = lhs.cpu.hasFreshValue ? (lhs.cpu.value ?? -1) : -1
                    let right = rhs.cpu.hasFreshValue ? (rhs.cpu.value ?? -1) : -1
                    if left != right { return left > right }
                    return lhs.title < rhs.title
                }
                .prefix(3)
                .map(make)
        case .memoryPressure:
            return snapshot.workloads
                .filter { $0.hasMembers }
                .sorted { (lhs, rhs) in
                    let left = lhs.footprint.hasFreshValue ? (lhs.footprint.value ?? 0) : 0
                    let right = rhs.footprint.hasFreshValue ? (rhs.footprint.value ?? 0) : 0
                    if left != right { return left > right }
                    return lhs.title < rhs.title
                }
                .prefix(3)
                .map(make)
        }
    }

    // MARK: - Tiện ích thời gian

    private func windowStartDate(
        duration: Duration,
        now: ContinuousClock.Instant,
        fallback: Date
    ) -> Date {
        let windowStart = now - duration
        guard let point = cpuRun.first(where: { $0.instant >= windowStart }) ?? cpuRun.first else {
            return fallback
        }
        // Ngày của mẫu đầu cửa sổ, dịch theo khoảng monotonic tương ứng.
        let delta = windowStart - point.instant
        return point.date.addingTimeInterval(Self.seconds(of: delta))
    }

    private func dateAt(_ instant: ContinuousClock.Instant, input: AlertEngineInput) -> Date {
        if let pointDate = cpuRun.first(where: { $0.instant == instant })?.date {
            return pointDate
        }
        // Mẫu bộ nhớ không nằm trong cpuRun; xấp xỉ bằng ngày hiện tại trừ khoảng đã trôi.
        let delta = input.instant - instant
        return input.date.addingTimeInterval(-Self.seconds(of: delta))
    }

    static func seconds(of duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }
}
