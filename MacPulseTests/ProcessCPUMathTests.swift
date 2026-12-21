import Darwin
import Testing
@testable import MacPulse

@Suite("ProcessCPUMath")
struct ProcessCPUMathTests {
    private let clock = ContinuousClock()
    private let nanosecondsPerTick = 125.0 / 3.0

    private func sample(
        user: UInt64,
        system: UInt64,
        at instant: ContinuousClock.Instant
    ) -> ProcessCPUMath.TickSample {
        ProcessCPUMath.TickSample(userTicks: user, systemTicks: system, instant: instant)
    }

    @Test("Mach timebase 125/3 được đổi đúng sang nanoseconds mỗi tick")
    func timebaseConversion() {
        var timebase = mach_timebase_info_data_t(numer: 125, denom: 3)
        let value = ProcessCPUMath.nanosecondsPerTick(from: timebase)
        #expect(value != nil)
        #expect(abs((value ?? 0) - (125.0 / 3.0)) < 1e-9)

        timebase = mach_timebase_info_data_t(numer: 0, denom: 3)
        #expect(ProcessCPUMath.nanosecondsPerTick(from: timebase) == nil)
        timebase = mach_timebase_info_data_t(numer: 125, denom: 0)
        #expect(ProcessCPUMath.nanosecondsPerTick(from: timebase) == nil)
    }

    @Test("Một logical core bận hoàn toàn là 100%, hai luồng là 200%")
    func percentUsesTimebaseAndElapsed() {
        let start = clock.now
        let baseline = sample(user: 1_000, system: 500, at: start)
        // 24.000.000 ticks × 125/3 ns = 1 giây CPU trong 1 giây elapsed.
        // Chia đều cho user (+20.000.000) và system (+4.000.000).
        let oneCore = sample(user: 20_001_000, system: 4_000_500, at: start + .seconds(1))
        let one = ProcessCPUMath.percent(
            previous: baseline, current: oneCore, nanosecondsPerTick: nanosecondsPerTick
        )
        #expect(one != nil)
        #expect(abs((one ?? 0) - 100) < 1e-6)

        let twoCores = sample(user: 40_001_000, system: 8_000_500, at: start + .seconds(1))
        let two = ProcessCPUMath.percent(
            previous: baseline, current: twoCores, nanosecondsPerTick: nanosecondsPerTick
        )
        #expect(two != nil)
        #expect(abs((two ?? 0) - 200) < 1e-6)
    }

    @Test("Đọc thành công ra 0 tick là 0% hợp lệ, không phải unavailable")
    func zeroDeltaIsAvailableZero() {
        let start = clock.now
        let baseline = sample(user: 100, system: 100, at: start)
        let current = sample(user: 100, system: 100, at: start + .seconds(2))
        let percent = ProcessCPUMath.percent(
            previous: baseline, current: current, nanosecondsPerTick: nanosecondsPerTick
        )
        #expect(percent == 0)
    }

    @Test("Gap quá 15 giây trả nil; đúng 15 giây vẫn dùng được")
    func sampleGap() {
        let start = clock.now
        let baseline = sample(user: 0, system: 0, at: start)
        let atLimit = sample(
            user: 24_000_000 * 15, system: 0, at: start + ProcessCPUMath.maximumSampleGap
        )
        #expect(ProcessCPUMath.maximumSampleGap == .seconds(15))
        #expect(ProcessCPUMath.percent(previous: baseline, current: atLimit, nanosecondsPerTick: nanosecondsPerTick) != nil)

        let overLimit = sample(
            user: 24_000_000 * 15, system: 0, at: start + .seconds(15) + .milliseconds(1)
        )
        #expect(ProcessCPUMath.percent(previous: baseline, current: overLimit, nanosecondsPerTick: nanosecondsPerTick) == nil)
    }

    @Test("Counter giảm hoặc elapsed không dương trả nil")
    func counterResetAndNonPositiveElapsed() {
        let start = clock.now
        let baseline = sample(user: 5_000, system: 5_000, at: start)

        let resetUser = sample(user: 4_999, system: 6_000, at: start + .seconds(2))
        #expect(ProcessCPUMath.percent(previous: baseline, current: resetUser, nanosecondsPerTick: nanosecondsPerTick) == nil)

        let resetSystem = sample(user: 6_000, system: 4_999, at: start + .seconds(2))
        #expect(ProcessCPUMath.percent(previous: baseline, current: resetSystem, nanosecondsPerTick: nanosecondsPerTick) == nil)

        let sameTime = sample(user: 6_000, system: 6_000, at: start)
        #expect(ProcessCPUMath.percent(previous: baseline, current: sameTime, nanosecondsPerTick: nanosecondsPerTick) == nil)

        let earlier = sample(user: 6_000, system: 6_000, at: start - .seconds(1))
        #expect(ProcessCPUMath.percent(previous: baseline, current: earlier, nanosecondsPerTick: nanosecondsPerTick) == nil)
    }

    @Test("Timebase không hợp lệ trả nil thay vì chia cho 0 hoặc NaN")
    func invalidTimebaseIsRejected() {
        let start = clock.now
        let baseline = sample(user: 0, system: 0, at: start)
        let current = sample(user: 24_000_000, system: 0, at: start + .seconds(1))
        #expect(ProcessCPUMath.percent(previous: baseline, current: current, nanosecondsPerTick: 0) == nil)
        #expect(ProcessCPUMath.percent(previous: baseline, current: current, nanosecondsPerTick: .nan) == nil)
        #expect(ProcessCPUMath.percent(previous: baseline, current: current, nanosecondsPerTick: .infinity) == nil)
        #expect(ProcessCPUMath.percent(previous: baseline, current: current, nanosecondsPerTick: -1) == nil)
    }
}
