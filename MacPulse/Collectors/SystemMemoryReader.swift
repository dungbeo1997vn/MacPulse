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

    /// Vị trí (word) của `compressor_page_count` trong `vm_statistics64`:
    /// các trường đầu giữ nguyên vị trí khi struct được thêm trường ở cuối
    /// giữa các phiên bản macOS, nên giải mã theo word dùng được cả khi
    /// kernel cũ trả count nhỏ hơn kích thước struct của SDK mới.
    static let compressorWordIndex = 32

    /// RAM đã dùng theo công thức của Activity Monitor:
    /// App Memory (active + inactive + speculative − purgeable) + Wired + Compressor.
    func usedBytes() -> MetricReading<UInt64> {
        var pageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &pageSize) == KERN_SUCCESS, pageSize > 0 else {
            return .unavailable(.readFailed, unit: "bytes", source: Self.memoryUsedSource)
        }
        let wordCount = MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        var words = [Int32](repeating: 0, count: wordCount)
        var count = mach_msg_type_number_t(words.count)
        var result = words.withUnsafeMutableBufferPointer { buffer in
            host_statistics64(mach_host_self(), HOST_VM_INFO64, buffer.baseAddress, &count)
        }
        if result == KERN_INVALID_ARGUMENT, count > words.count {
            // Kernel của phiên bản mới hơn cần buffer lớn hơn SDK hiện tại:
            // nó báo count cần thiết qua tham số ra — cấp lại đúng kích
            // thước đó rồi gọi lại một lần, không phụ thuộc struct của SDK.
            words = [Int32](repeating: 0, count: Int(count))
            result = words.withUnsafeMutableBufferPointer { buffer in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, buffer.baseAddress, &count)
            }
        }
        // Mach trả kern_return_t, không đặt errno — không suy ra lý do từ errno.
        guard result == KERN_SUCCESS else {
            let reason: MetricUnavailableReason = result == KERN_INVALID_ARGUMENT ? .invalidResponse : .readFailed
            return .unavailable(reason, unit: "bytes", source: Self.memoryUsedSource)
        }
        guard count > Self.compressorWordIndex,
              let used = Self.usedBytes(words: words, returnedCount: Int(count), pageSize: UInt64(pageSize)) else {
            return .unavailable(.invalidResponse, unit: "bytes", source: Self.memoryUsedSource)
        }
        return .available(used, unit: "bytes", source: Self.memoryUsedSource, capturedAt: Date())
    }

    /// Giải mã các trường RAM từ mảng word thô và tính số byte đã dùng.
    /// `returnedCount` là số word kernel thật sự ghi (khác nhau theo phiên
    /// bản macOS); cần đủ tới `compressorWordIndex`.
    static func usedBytes(words: [Int32], returnedCount: Int, pageSize: UInt64) -> UInt64? {
        guard returnedCount > Self.compressorWordIndex, words.count > Self.compressorWordIndex else { return nil }
        var stats = vm_statistics64_data_t()
        stats.active_count = natural_t(bitPattern: words[1])
        stats.inactive_count = natural_t(bitPattern: words[2])
        stats.wire_count = natural_t(bitPattern: words[3])
        stats.purgeable_count = natural_t(bitPattern: words[22])
        stats.speculative_count = natural_t(bitPattern: words[23])
        stats.compressor_page_count = natural_t(bitPattern: words[Self.compressorWordIndex])
        return usedBytes(from: stats, pageSize: pageSize)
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
