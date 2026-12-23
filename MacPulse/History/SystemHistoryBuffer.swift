import Foundation

/// Số liệu workload tối thiểu giữ trong lịch sử RAM (chỉ nhóm đã phân loại).
struct WorkloadHistoryPoint: Sendable, Equatable, Hashable {
    let groupID: WorkloadGroupID
    let title: String
    let cpuPercent: Double?
    let footprintBytes: UInt64?
}

/// Một mẫu hệ thống trong ring buffer. Giá trị nil khi nguồn thiếu/stale,
/// không điền số thay thế. `segment` tăng sau sleep/gap để chart đứt đoạn.
struct HistorySample: Sendable, Equatable, Identifiable {
    let sequence: Int64
    let instant: ContinuousClock.Instant
    let date: Date
    let segment: Int
    let cpuBusy: Double?
    let pressure: MemoryPressure?
    let memoryUsedBytes: UInt64?
    let swapUsedBytes: UInt64?
    let workloads: [WorkloadHistoryPoint]
    /// RPM từng quạt tại mẫu; `nil` từng phần tử khi kênh không đọc tươi.
    let fanRPMs: [Double?]
    /// Trạng thái nhiệt hệ thống tại mẫu (bậc trạng thái, không phải °C).
    let thermalLevel: ThermalLevel?
    /// Nhiệt độ CPU tại mẫu theo °C.
    let cpuTemperature: Double?

    var id: Int64 { sequence }
}

/// Ring buffer lịch sử trong bộ nhớ: cửa sổ theo thời gian monotonic,
/// giới hạn cứng số điểm, mặc định không ghi đĩa (saved sessions là M4b).
struct SystemHistoryBuffer: Sendable {
    private(set) var samples: [HistorySample] = []
    private var segment = 0
    private var nextSequence: Int64 = 0
    private var lastInstant: ContinuousClock.Instant?

    var currentSegment: Int { segment }

    /// Thêm mẫu; trả về mẫu đã lưu. Nếu khoảng trống vượt gap tối đa thì bắt đầu đoạn mới.
    mutating func append(
        instant: ContinuousClock.Instant,
        date: Date,
        cpuBusy: Double?,
        pressure: MemoryPressure?,
        memoryUsedBytes: UInt64? = nil,
        swapUsedBytes: UInt64?,
        workloads: WorkloadSnapshot?,
        fanRPMs: [Double?] = [],
        thermalLevel: ThermalLevel? = nil,
        cpuTemperature: Double? = nil,
        window: Duration,
        maximumGap: Duration,
        maximumPoints: Int = 300
    ) -> HistorySample {
        if let lastInstant, instant - lastInstant > maximumGap {
            segment += 1
        }
        lastInstant = instant

        let points: [WorkloadHistoryPoint] = (workloads?.workloads ?? []).compactMap { usage in
            guard usage.hasMembers else { return nil }
            return WorkloadHistoryPoint(
                groupID: usage.id,
                title: usage.title,
                cpuPercent: usage.cpu.hasFreshValue ? usage.cpu.value : nil,
                footprintBytes: usage.footprint.hasFreshValue ? usage.footprint.value : nil
            )
        }

        let sample = HistorySample(
            sequence: nextSequence,
            instant: instant,
            date: date,
            segment: segment,
            cpuBusy: cpuBusy,
            pressure: pressure,
            memoryUsedBytes: memoryUsedBytes,
            swapUsedBytes: swapUsedBytes,
            workloads: points,
            fanRPMs: fanRPMs,
            thermalLevel: thermalLevel,
            cpuTemperature: cpuTemperature
        )
        nextSequence += 1
        samples.append(sample)
        prune(now: instant, window: window, maximumPoints: maximumPoints)
        return sample
    }

    /// Đánh dấu đứt đoạn (sleep/wake, mất mẫu). Mẫu kế tiếp thuộc đoạn mới.
    mutating func breakSegment() {
        segment += 1
        lastInstant = nil
    }

    mutating func reset() {
        samples.removeAll()
        lastInstant = nil
    }

    /// Mẫu có `date` gần nhất với mốc cho trước (dùng để tính thay đổi footprint).
    func workloadPoints(near date: Date) -> [WorkloadHistoryPoint] {
        samples.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) })?.workloads ?? []
    }

    func samples(in interval: ClosedRange<Date>) -> [HistorySample] {
        samples.filter { interval.contains($0.date) }
    }

    private mutating func prune(now: ContinuousClock.Instant, window: Duration, maximumPoints: Int) {
        let cutoff = now - window
        samples.removeAll { $0.instant < cutoff }
        if samples.count > maximumPoints {
            samples.removeFirst(samples.count - maximumPoints)
        }
    }
}
