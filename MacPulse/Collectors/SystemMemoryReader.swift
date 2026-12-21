import Darwin
import Foundation

struct SystemMemoryReader: Sendable {
    static let pressureSource = "sysctl kern.memorystatus_vm_pressure_level"
    static let swapSource = "sysctl vm.swapusage"

    func pressure() -> MetricReading<MemoryPressure> {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
            return .unavailable(Self.failure(errno), unit: "mức", source: Self.pressureSource)
        }
        guard size == MemoryLayout<Int32>.size else {
            return .unavailable(.invalidResponse, unit: "mức", source: Self.pressureSource)
        }

        let pressure: MemoryPressure
        switch level {
        case 1: pressure = .normal
        case 2: pressure = .warning
        case 4: pressure = .critical
        default: return .unavailable(.invalidResponse, unit: "mức", source: Self.pressureSource)
        }
        return .available(pressure, unit: "mức", source: Self.pressureSource, capturedAt: Date())
    }

    func swapUsed() -> MetricReading<UInt64> {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else {
            return .unavailable(Self.failure(errno), unit: "bytes", source: Self.swapSource)
        }
        guard size == MemoryLayout<xsw_usage>.size, usage.xsu_used <= usage.xsu_total else {
            return .unavailable(.invalidResponse, unit: "bytes", source: Self.swapSource)
        }
        return .available(usage.xsu_used, unit: "bytes", source: Self.swapSource, capturedAt: Date())
    }

    private static func failure(_ error: Int32) -> MetricUnavailableReason {
        switch error {
        case ENOENT, ENOTSUP: return .notCollected
        case EPERM, EACCES: return .permissionDenied
        default: return .readFailed
        }
    }
}
