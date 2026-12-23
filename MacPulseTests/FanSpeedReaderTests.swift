import Foundation
import Testing
@testable import MacPulse

struct FanSpeedReaderTests {
    @Test func decodesLittleEndianFloat() {
        var bytes: [UInt8] = []
        var value: Float = 2_321.5
        withUnsafeBytes(of: &value) { bytes = Array($0) }
        #expect(FanSpeedReader.decodeFloat32LE(bytes[...]) == 2_321.5)
    }

    @Test func decodesZeroFloat() {
        #expect(FanSpeedReader.decodeFloat32LE([0, 0, 0, 0][...]) == 0)
    }

    @Test func decodesFPE2BigEndianFixedPoint() {
        // 0x09C4 = 2500 nguyên, 0x8000/65536 = 0.5 phân số.
        #expect(FanSpeedReader.decodeFPE2([0x09, 0xC4, 0x80, 0x00][...]) == 2_500.5)
    }

    @Test func rejectsWrongLength() {
        #expect(FanSpeedReader.decodeFloat32LE([0, 0, 0][...]) == nil)
        #expect(FanSpeedReader.decodeFPE2([0, 0, 0, 0, 0][...]) == nil)
    }

    @Test func compactLineJoinsFans() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let fans: [MetricReading<Double>] = [
            .available(2_321, unit: "RPM", source: "test", capturedAt: now),
            .available(2_521, unit: "RPM", source: "test", capturedAt: now)
        ]
        #expect(FanSpeedText.compactLine(fans: fans) == "Fan 0 2,321 RPM · Fan 1 2,521 RPM")
        #expect(FanSpeedText.compactLine(fans: []) == "")
    }

    @Test func compactLineShowsUnavailableChannel() {
        let fans: [MetricReading<Double>] = [
            .unavailable(.readFailed, unit: "RPM", source: "test")
        ]
        #expect(FanSpeedText.compactLine(fans: fans) == "Fan 0 Unavailable")
    }

    @Test func hottestCPUValueTakesMaxInRange() {
        #expect(FanSpeedReader.hottestCPUValue([49.3, 51.2, 50.1, 50.3]) == 51.2)
        #expect(FanSpeedReader.hottestCPUValue([0, 120]) == 120)
    }

    @Test func hottestCPUValueRejectsOutOfRangeAndEmpty() {
        #expect(FanSpeedReader.hottestCPUValue([]) == nil)
        #expect(FanSpeedReader.hottestCPUValue([.nan, .infinity, -5, 121]) == nil)
        #expect(FanSpeedReader.hottestCPUValue([.nan, 42.5]) == 42.5)
    }

    @Test func celsiusFormatRoundsToInteger() {
        #expect(OverviewFormat.celsius(56.4) == "56°C")
        #expect(OverviewFormat.celsius(65.9) == "66°C")
    }

    @Test func rpmFormatGroupsThousands() {
        #expect(OverviewFormat.rpm(2_521) == "2,521 RPM")
        #expect(OverviewFormat.rpm(0) == "0 RPM")
    }
}
