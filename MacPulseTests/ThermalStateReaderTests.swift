import Foundation
import Testing
@testable import MacPulse

struct ThermalStateReaderTests {
    @Test func mapsSystemStates() {
        #expect(ThermalStateReader.level(.nominal) == .nominal)
        #expect(ThermalStateReader.level(.fair) == .fair)
        #expect(ThermalStateReader.level(.serious) == .serious)
        #expect(ThermalStateReader.level(.critical) == .critical)
    }

    @Test func readingCarriesSourceUnitAndTime() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let reading = ThermalStateReader().reading(at: now, state: .serious)
        #expect(reading.value == .serious)
        #expect(reading.hasFreshValue)
        #expect(reading.unit == ThermalStateReader.unit)
        #expect(reading.source == ThermalStateReader.source)
        #expect(reading.capturedAt == now)
    }

    @Test func thermalTextShowsLevelNotDegrees() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let fair = MetricReading<ThermalLevel>.available(
            .fair, unit: "level", source: "test", capturedAt: now
        )
        #expect(ThermalText.value(fair) == "Thermal Fair")
        #expect(ThermalText.accessibilityLabel(fair) == "Thermal state: Fair")
    }

    @Test func thermalTextShowsCPUValueWhenFresh() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let cpu = MetricReading<Double>.available(56.4, unit: "°C", source: "test", capturedAt: now)
        #expect(ThermalText.cpuValue(cpu) == "CPU 56°C")
        #expect(ThermalText.cpuAccessibilityLabel(cpu) == "CPU temperature: 56°C")
        #expect(ThermalText.cpuValue(nil) == nil)
        let missing = MetricReading<Double>.unavailable(.notCollected, unit: "°C", source: "test")
        #expect(ThermalText.cpuValue(missing) == nil)
    }

    @Test func thermalCompactLineJoinsThermalAndCPU() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)
        let thermal = MetricReading<ThermalLevel>.available(.nominal, unit: "level", source: "test", capturedAt: now)
        let cpu = MetricReading<Double>.available(66.2, unit: "°C", source: "test", capturedAt: now)
        #expect(ThermalText.compactLine(thermal: thermal, cpuTemperature: cpu) == "Thermal Nominal · CPU 66°C")
        #expect(ThermalText.compactLine(thermal: thermal, cpuTemperature: nil) == "Thermal Nominal")
        #expect(ThermalText.compactLine(thermal: nil, cpuTemperature: cpu) == "CPU 66°C")
        #expect(ThermalText.compactLine(thermal: nil, cpuTemperature: nil) == "")
    }

    @Test func thermalTextShowsUnavailableReason() {
        let missing = MetricReading<ThermalLevel>.unavailable(
            .notCollected, unit: "level", source: "test"
        )
        #expect(ThermalText.value(missing) == "Thermal Unavailable")
        #expect(ThermalText.accessibilityLabel(missing) == "Thermal state: No data")
    }
}
