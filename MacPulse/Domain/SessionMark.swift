import Foundation

/// Mốc phiên do người dùng đặt thủ công trên biểu đồ lịch sử (chỉ lưu trong
/// RAM của lượt chạy; lưu xuống đĩa thuộc M4b).
struct SessionMark: Identifiable, Sendable, Equatable, Hashable {
    let id: UUID
    let date: Date
    let label: String

    init(id: UUID = UUID(), date: Date, label: String) {
        self.id = id
        self.date = date
        self.label = label
    }

    /// Nhãn đặt sẵn cho nút đặt mốc.
    enum Preset: String, CaseIterable, Sendable {
        case buildStarted = "Build started"
        case buildFinished = "Build finished"
        case note = "Mark"
    }
}

/// Số liệu quanh một mốc, lấy từ mẫu lịch sử gần mốc nhất.
struct SessionMarkDetail: Sendable, Equatable {
    let sampleDate: Date
    let cpuBusy: Double?
    let pressure: MemoryPressure?
    let swapUsedBytes: UInt64?
    let fanRPMs: [Double?]
    let thermalLevel: ThermalLevel?
    let cpuTemperature: Double?
    let topWorkloadTitle: String?
    let topWorkloadCPUPercent: Double?
    let topWorkloadFootprintBytes: UInt64?

    init(sample: HistorySample) {
        sampleDate = sample.date
        cpuBusy = sample.cpuBusy
        pressure = sample.pressure
        swapUsedBytes = sample.swapUsedBytes
        fanRPMs = sample.fanRPMs
        thermalLevel = sample.thermalLevel
        cpuTemperature = sample.cpuTemperature

        // Ưu tiên workload góp tải CPU lớn nhất; mọi CPU đều thiếu thì lấy
        // footprint lớn nhất để vẫn có ngữ cảnh quanh mốc.
        if let top = sample.workloads.max(by: { ($0.cpuPercent ?? -1) < ($1.cpuPercent ?? -1) }),
           top.cpuPercent != nil {
            topWorkloadTitle = top.title
            topWorkloadCPUPercent = top.cpuPercent
            topWorkloadFootprintBytes = top.footprintBytes
        } else if let top = sample.workloads.max(by: { ($0.footprintBytes ?? 0) < ($1.footprintBytes ?? 0) }),
                  top.footprintBytes != nil {
            topWorkloadTitle = top.title
            topWorkloadCPUPercent = top.cpuPercent
            topWorkloadFootprintBytes = top.footprintBytes
        } else {
            topWorkloadTitle = nil
            topWorkloadCPUPercent = nil
            topWorkloadFootprintBytes = nil
        }
    }
}

enum SessionMarkLookup {
    /// Chi tiết quanh mốc từ mẫu gần nhất trong cùng đoạn; trả `nil` khi mốc
    /// nằm trong gap (khác đoạn), ngoài cửa sổ lịch sử còn giữ, hoặc mẫu gần
    /// nhất xa hơn dung sai — không nội suy qua đoạn thiếu dữ liệu.
    static func detail(
        near date: Date,
        in samples: [HistorySample],
        tolerance: TimeInterval = 10
    ) -> SessionMarkDetail? {
        let sorted = samples.sorted { $0.date < $1.date }
        let previous = sorted.last { $0.date <= date }
        let next = sorted.first { $0.date >= date }

        if let previous, let next, previous.segment != next.segment {
            return nil
        }
        let candidates = [previous, next].compactMap { $0 }
        guard let nearest = candidates.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        }), abs(nearest.date.timeIntervalSince(date)) <= tolerance else {
            return nil
        }
        return SessionMarkDetail(sample: nearest)
    }
}
