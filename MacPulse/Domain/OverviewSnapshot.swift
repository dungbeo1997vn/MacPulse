import Foundation

/// Tham chiếu của máy dùng để diễn giải metric.
struct SystemReference: Sendable, Equatable {
    let logicalCoreCount: Int
    let physicalMemoryBytes: UInt64

    static var current: SystemReference {
        let info = ProcessInfo.processInfo
        return SystemReference(
            logicalCoreCount: info.processorCount,
            physicalMemoryBytes: info.physicalMemory
        )
    }
}

enum MemoryPressure: String, Sendable, Equatable {
    case normal = "Normal"
    case warning = "Warning"
    case critical = "Critical"
}

/// Trạng thái nhiệt hệ thống qua `ProcessInfo.thermalState`.
/// Đây là bậc trạng thái của hệ điều hành, không phải nhiệt độ theo °C.
enum ThermalLevel: String, Sendable, Equatable, Hashable {
    case nominal = "Nominal"
    case fair = "Fair"
    case serious = "Serious"
    case critical = "Critical"
}

struct SystemReadings: Sendable {
    let sampledAt: Date
    let totalCPU: MetricReading<Double>
    let pressure: MetricReading<MemoryPressure>
    let memoryUsed: MetricReading<UInt64>
    let swapUsed: MetricReading<UInt64>
    /// RPM từng quạt (`F0Ac`, `F1Ac`, …); rỗng khi máy không có quạt.
    let fans: [MetricReading<Double>]
    /// Trạng thái nhiệt hệ thống; không phải nhiệt độ °C.
    let thermal: MetricReading<ThermalLevel>
    /// Nhiệt độ CPU theo °C (lớn nhất trong `TC10`–`TC13`); unavailable trên
    /// máy không có các key này.
    let cpuTemperature: MetricReading<Double>
}

struct OverviewSnapshot: Sendable {
    let system: SystemReadings?
    let reference: SystemReference
    let apps: [AppUsage]?
    let appsSampledAt: Date?
    let workloads: WorkloadSnapshot?
    let workloadsSampledAt: Date?

    init(
        system: SystemReadings?,
        reference: SystemReference,
        apps: [AppUsage]?,
        appsSampledAt: Date?,
        workloads: WorkloadSnapshot? = nil,
        workloadsSampledAt: Date? = nil
    ) {
        self.system = system
        self.reference = reference
        self.apps = apps
        self.appsSampledAt = appsSampledAt
        self.workloads = workloads
        self.workloadsSampledAt = workloadsSampledAt
    }

    var totalCPU: MetricReading<Double>? { system?.totalCPU }
}
