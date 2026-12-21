import Darwin
import Foundation

struct SystemMemoryReader: Sendable {
    static let pressureSource = "sysctl kern.memorystatus_vm_pressure_level"
    static let swapSource = "sysctl vm.swapusage"
    static let memoryUsedSource = "Mach host_statistics64 · HOST_VM_INFO64"

    func pressure() -> MetricReading<MemoryPressure> {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
            return .unavailable(Self.failure(errno), unit: "level", source: Self.pressureSource)
        }
        guard size == MemoryLayout<Int32>.size else {
            return .unavailable(.invalidResponse, unit: "level", source: Self.pressureSource)
        }

        let pressure: MemoryPressure
        switch level {
        case 1: pressure = .normal
        case 2: pressure = .warning
        case 4: pressure = .critical
        default: return .unavailable(.invalidResponse, unit: "level", source: Self.pressureSource)
        }
        return .available(pressure, unit: "level", source: Self.pressureSource, capturedAt: Date())
    }

    /// RAM đã dùng theo công thức của Activity Monitor:
    /// App Memory (active + inactive + speculative − purgeable) + Wired + Compressor.
    func usedBytes() -> MetricReading<UInt64> {
        var pageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &pageSize) == KERN_SUCCESS, pageSize > 0 else {
            return .unavailable(.readFailed, unit: "bytes", source: Self.memoryUsedSource)
        }
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS,
              count == mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size),
              let used = Self.usedBytes(from: stats, pageSize: UInt64(pageSize)) else {
            return .unavailable(Self.failure(errno), unit: "bytes", source: Self.memoryUsedSource)
        }
        return .available(used, unit: "bytes", source: Self.memoryUsedSource, capturedAt: Date())
    }

    /// Tính số trang đã dùng từ `vm_statistics64_data_t`, bão hoà ở 0 và chống tràn.
    static func usedBytes(from stats: vm_statistics64_data_t, pageSize: UInt64) -> UInt64? {
        guard pageSize > 0 else { return nil }
        let appPages = UInt64(stats.active_count) &+ UInt64(stats.inactive_count) &+ UInt64(stats.speculative_count)
        let appUsedPages = appPages >= UInt64(stats.purgeable_count) ? appPages - UInt64(stats.purgeable_count) : 0
        let totalPages = appUsedPages &+ UInt64(stats.wire_count) &+ UInt64(stats.compressor_page_count)
        guard totalPages <= UInt64.max / pageSize else { return nil }
        return totalPages * pageSize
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
