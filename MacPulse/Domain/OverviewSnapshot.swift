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
    case normal = "Bình thường"
    case warning = "Cảnh báo"
    case critical = "Nghiêm trọng"
}

struct SystemReadings: Sendable {
    let sampledAt: Date
    let totalCPU: MetricReading<Double>
    let pressure: MetricReading<MemoryPressure>
    let swapUsed: MetricReading<UInt64>
}

struct OverviewSnapshot: Sendable {
    let system: SystemReadings?
    let reference: SystemReference
    let apps: [AppUsage]?
    let appsSampledAt: Date?

    var totalCPU: MetricReading<Double>? { system?.totalCPU }
}
