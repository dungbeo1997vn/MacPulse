import Darwin
import Foundation

/// Số học CPU theo tiến trình: cộng delta user/system ticks, đổi sang
/// nanoseconds bằng Mach timebase và chia cho elapsed monotonic.
///
/// Tách khỏi actor để test trực tiếp timebase, gap và counter reset.
enum ProcessCPUMath {
    static let maximumSampleGap: Duration = .seconds(15)

    struct TickSample: Sendable, Equatable {
        let userTicks: UInt64
        let systemTicks: UInt64
        let instant: ContinuousClock.Instant
    }

    static func nanosecondsPerTick(from timebase: mach_timebase_info_data_t) -> Double? {
        guard timebase.numer > 0, timebase.denom > 0 else { return nil }
        return Double(timebase.numer) / Double(timebase.denom)
    }

    /// Trả về % theo một logical core (có thể > 100), hoặc nil khi:
    /// timebase không hợp lệ, counter giảm, elapsed không dương, hoặc gap > 15 giây.
    /// Người gọi tự quyết định lý do unavailable tương ứng.
    static func percent(
        previous: TickSample,
        current: TickSample,
        nanosecondsPerTick: Double
    ) -> Double? {
        guard nanosecondsPerTick.isFinite, nanosecondsPerTick > 0,
              current.userTicks >= previous.userTicks,
              current.systemTicks >= previous.systemTicks else {
            return nil
        }
        let elapsed = current.instant - previous.instant
        guard elapsed > .zero, elapsed <= maximumSampleGap else { return nil }
        let elapsedNanoseconds = nanoseconds(of: elapsed)
        guard elapsedNanoseconds > 0 else { return nil }

        // Đổi từng phần sang Double trước khi cộng để tránh overflow UInt64.
        let userTicks = Double(current.userTicks - previous.userTicks)
        let systemTicks = Double(current.systemTicks - previous.systemTicks)
        return 100 * (userTicks + systemTicks) * nanosecondsPerTick / elapsedNanoseconds
    }

    static func nanoseconds(of duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) * 1e9 + Double(parts.attoseconds) / 1e9
    }
}
