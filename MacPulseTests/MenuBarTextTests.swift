import Foundation
import Testing
@testable import MacPulse

struct MenuBarTextTests {
    private static let gib: UInt64 = 1_073_741_824
    private let now = Date(timeIntervalSinceReferenceDate: 1_000_000)

    private func cpu(_ value: Double) -> MetricReading<Double> {
        .available(value, unit: "%", source: "test", capturedAt: now)
    }

    private func ram(_ bytes: UInt64) -> MetricReading<UInt64> {
        .available(bytes, unit: "bytes", source: "test", capturedAt: now)
    }

    @Test func cpuFreshValueIsPercent() {
        #expect(MenuBarText.cpu(cpu(23.4)) == "23%")
    }

    @Test func cpuWarmingUpHasNoFakeZero() {
        let reading = MetricReading<Double>.unavailable(.warmingUp, unit: "%", source: "test")
        #expect(MenuBarText.cpu(reading) == "--%")
        #expect(MenuBarText.cpu(nil) == "--%")
    }

    @Test func menuBarHidesStaleNumbers() {
        #expect(MenuBarText.cpu(cpu(23.4).markingStale()) == "--%")
        #expect(MenuBarText.ram(used: ram(18 * Self.gib).markingStale(), totalBytes: 32 * Self.gib) == "--")
    }

    @Test func ramShowsUsedOverTotalInGiB() {
        let used = ram(UInt64(18.2 * Double(Self.gib)))
        #expect(MenuBarText.ram(used: used, totalBytes: 32 * Self.gib) == "18.2/32 GiB")
        #expect(MenuBarText.usedPercent(used: used, totalBytes: 32 * Self.gib) == "57%")
    }

    @Test func ramUnavailableShowsPlaceholder() {
        let reading = MetricReading<UInt64>.unavailable(.warmingUp, unit: "bytes", source: "test")
        #expect(MenuBarText.ram(used: reading, totalBytes: 32 * Self.gib) == "--")
        #expect(MenuBarText.usedPercent(used: reading, totalBytes: 32 * Self.gib) == "—")
    }

    @Test func ramSlotSampleCoversWorstCaseLength() {
        #expect(MenuBarText.ramSlotSample(totalBytes: 32 * Self.gib) == "99.9/32 GiB")
        #expect(MenuBarText.ramSlotSample(totalBytes: 128 * Self.gib) == "999.9/128 GiB")
        #expect(MenuBarText.ramSlotSample(totalBytes: 512 * 1_048_576) == "1023/1024 MiB")
    }

    @Test func slotWidthFitsLongestSample() {
        #expect(MenuBarText.slotWidth("100%") > MenuBarText.slotWidth("8%"))
        #expect(MenuBarText.slotWidth("99.9/32 GiB") > MenuBarText.slotWidth("9.9/32 GiB"))
    }

    @Test func labelWidthDependsOnlyOnTotalMemory() {
        let width32 = MenuBarText.labelWidth(totalBytes: 32 * Self.gib)
        let width128 = MenuBarText.labelWidth(totalBytes: 128 * Self.gib)
        #expect(width32 > 0)
        #expect(width128 > width32)
    }

    @Test func pressureWordComesFromReading() {
        let normal = MetricReading<MemoryPressure>.available(
            .normal, unit: "level", source: "test", capturedAt: now
        )
        #expect(MenuBarText.pressure(normal) == "Normal")
        let warming = MetricReading<MemoryPressure>.unavailable(
            .warmingUp, unit: "level", source: "test"
        )
        #expect(MenuBarText.pressure(warming) == "Warming up")
        #expect(MenuBarText.pressure(normal.markingStale()) == "Stale")
        #expect(MenuBarText.pressure(nil) == "No data")
    }
}
