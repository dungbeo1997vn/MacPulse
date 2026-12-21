import Darwin
import Foundation

/// Đọc CPU toàn máy từ hai mẫu `host_processor_info(PROCESSOR_CPU_LOAD_INFO)`.
///
/// Lấy baseline mới ở mẫu đầu, khi đổi topology, counter reset hoặc gap vượt ngưỡng.
/// SystemSampler tạo lại collector sau sleep/wake.
struct HostCPUSampler: Sendable {
    static let source = "Mach host_processor_info"
    static let unit = "%"

    /// Tối đa 15 giây giữa hai lần đọc; vượt quá thì không dùng delta cũ.
    private static let maximumSampleGap: Duration = .seconds(15)

    private struct Totals: Sendable {
        let user: UInt64
        let system: UInt64
        let idle: UInt64
        let nice: UInt64
        let total: UInt64
        let logicalCores: Int
    }

    private var previous: Totals?
    private var previousInstant: ContinuousClock.Instant?

    /// Lấy mẫu tiếp theo. `timestamp` là thời điểm đọc dùng cho `capturedAt`.
    mutating func next(at timestamp: Date) -> MetricReading<Double> {
        let monotonicNow = ContinuousClock().now
        defer { previousInstant = monotonicNow }

        switch Self.readHostTicks() {
        case .failure(let reason):
            previous = nil
            return .unavailable(reason, unit: Self.unit, source: Self.source)

        case .success(let current):
            if let baseline = self.previous,
               baseline.logicalCores == current.logicalCores,
               let baselineInstant = self.previousInstant,
               monotonicNow - baselineInstant <= Self.maximumSampleGap,
               let percent = Self.busyPercent(previous: baseline, current: current) {
                self.previous = current
                return .available(percent, unit: Self.unit, source: Self.source, capturedAt: timestamp)
            }
            // Chưa có baseline, vừa rebaseline hoặc topology thay đổi.
            self.previous = current
            return .unavailable(.warmingUp, unit: Self.unit, source: Self.source)
        }
    }

    private static func busyPercent(previous: Totals, current: Totals) -> Double? {
        guard current.user >= previous.user,
              current.system >= previous.system,
              current.idle >= previous.idle,
              current.nice >= previous.nice,
              current.total > previous.total else {
            return nil
        }
        let deltaBusy = (current.user - previous.user)
            + (current.system - previous.system)
            + (current.nice - previous.nice)
        let deltaTotal = current.total - previous.total
        guard deltaTotal > 0 else { return nil }
        let percent = 100.0 * Double(deltaBusy) / Double(deltaTotal)
        return min(max(percent, 0), 100)
    }

    private static func readHostTicks() -> Result<Totals, MetricUnavailableReason> {
        var processorCount: natural_t = 0
        var rawInfo: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0

        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let result = host_processor_info(
            host,
            PROCESSOR_CPU_LOAD_INFO,
            &processorCount,
            &rawInfo,
            &infoCount
        )

        guard result == KERN_SUCCESS, let info = rawInfo else {
            if let rawInfo {
                vm_deallocate(
                    mach_task_self_,
                    vm_address_t(bitPattern: rawInfo),
                    byteSize(of: infoCount)
                )
            }
            return .failure(.readFailed)
        }
        defer {
            vm_deallocate(
                mach_task_self_,
                vm_address_t(bitPattern: info),
                byteSize(of: infoCount)
            )
        }

        let logicalCores = Int(processorCount)
        let statesPerCore = Int(CPU_STATE_MAX)
        guard logicalCores > 0, Int(infoCount) >= logicalCores * statesPerCore else {
            return .failure(.invalidResponse)
        }

        // Mỗi phần tử Mach là một `integer_t`; buffer là mảng các
        // `processor_cpu_load_info` đúng bằng số logical core đã trả về.
        let loads = UnsafeRawPointer(info).assumingMemoryBound(to: processor_cpu_load_info.self)
        var user: UInt64 = 0
        var system: UInt64 = 0
        var idle: UInt64 = 0
        var nice: UInt64 = 0

        for index in 0..<logicalCores {
            // Thứ tự phần tử theo mach/machine.h:
            // 0 = CPU_STATE_USER, 1 = CPU_STATE_SYSTEM, 2 = CPU_STATE_IDLE, 3 = CPU_STATE_NICE.
            let ticks = loads[index].cpu_ticks
            user += UInt64(ticks.0)
            system += UInt64(ticks.1)
            idle += UInt64(ticks.2)
            nice += UInt64(ticks.3)
        }

        let total = user + system + idle + nice
        return .success(
            Totals(
                user: user,
                system: system,
                idle: idle,
                nice: nice,
                total: total,
                logicalCores: logicalCores
            )
        )
    }

    private static func byteSize(of count: mach_msg_type_number_t) -> vm_size_t {
        vm_size_t(count) * vm_size_t(MemoryLayout<integer_t>.stride)
    }
}
