import Foundation
import Testing
@testable import MacPulse

struct SessionMarkTests {
    private let baseDate = Date(timeIntervalSince1970: 1_800_000_000)

    private func sample(
        at seconds: Double,
        segment: Int = 0,
        cpu: Double? = 40,
        fans: [Double?] = [2_321, nil],
        thermal: ThermalLevel? = .fair,
        cpuTemp: Double? = 56.4,
        workloads: [WorkloadHistoryPoint] = []
    ) -> HistorySample {
        HistorySample(
            sequence: Int64(seconds),
            instant: ContinuousClock().now,
            date: baseDate.addingTimeInterval(seconds),
            segment: segment,
            cpuBusy: cpu,
            pressure: .warning,
            memoryUsedBytes: nil,
            swapUsedBytes: 0,
            workloads: workloads,
            fanRPMs: fans,
            thermalLevel: thermal,
            cpuTemperature: cpuTemp
        )
    }

    @Test func detailFromNearestSampleInSameSegment() {
        let samples = [sample(at: 0), sample(at: 10, cpu: 55), sample(at: 20, cpu: 70)]
        let detail = SessionMarkLookup.detail(near: baseDate.addingTimeInterval(11), in: samples)
        #expect(detail?.cpuBusy == 55)
        #expect(detail?.pressure == .warning)
        #expect(detail?.fanRPMs == [2_321, nil])
        #expect(detail?.thermalLevel == .fair)
        #expect(detail?.cpuTemperature == 56.4)
        #expect(detail?.sampleDate == baseDate.addingTimeInterval(10))
    }

    @Test func markAcrossSegmentGapReturnsNil() {
        let samples = [sample(at: 0, segment: 0), sample(at: 100, segment: 1)]
        #expect(SessionMarkLookup.detail(near: baseDate.addingTimeInterval(95), in: samples) == nil)
        #expect(SessionMarkLookup.detail(near: baseDate.addingTimeInterval(50), in: samples) == nil)
    }

    @Test func markBeyondToleranceReturnsNil() {
        let samples = [sample(at: 0), sample(at: 20)]
        #expect(SessionMarkLookup.detail(near: baseDate.addingTimeInterval(10), in: samples, tolerance: 5) == nil)
        #expect(SessionMarkLookup.detail(near: baseDate.addingTimeInterval(-60), in: samples) == nil)
        #expect(SessionMarkLookup.detail(near: baseDate.addingTimeInterval(-5), in: samples) != nil)
    }

    @Test func topWorkloadPrefersCPUThenFootprint() {
        let byCPU = SessionMarkDetail(sample: sample(at: 0, workloads: [
            WorkloadHistoryPoint(groupID: .tool(.xcode), title: "Xcode", cpuPercent: 30, footprintBytes: 100),
            WorkloadHistoryPoint(groupID: .tool(.vsCode), title: "VS Code", cpuPercent: 80, footprintBytes: 50)
        ]))
        #expect(byCPU.topWorkloadTitle == "VS Code")
        #expect(byCPU.topWorkloadCPUPercent == 80)

        let byFootprint = SessionMarkDetail(sample: sample(at: 0, workloads: [
            WorkloadHistoryPoint(groupID: .tool(.xcode), title: "Xcode", cpuPercent: nil, footprintBytes: 900),
            WorkloadHistoryPoint(groupID: .tool(.vsCode), title: "VS Code", cpuPercent: nil, footprintBytes: 100)
        ]))
        #expect(byFootprint.topWorkloadTitle == "Xcode")
        #expect(byFootprint.topWorkloadCPUPercent == nil)
        #expect(byFootprint.topWorkloadFootprintBytes == 900)
    }

    @Test func bufferStoresFanThermalAndCPUTemperature() {
        var buffer = SystemHistoryBuffer()
        _ = buffer.append(
            instant: ContinuousClock().now,
            date: baseDate,
            cpuBusy: 40,
            pressure: .normal,
            swapUsedBytes: 0,
            workloads: nil,
            fanRPMs: [2_321, nil],
            thermalLevel: .serious,
            cpuTemperature: 71.2,
            window: .seconds(300),
            maximumGap: .seconds(15)
        )
        #expect(buffer.samples.first?.fanRPMs == [2_321, nil])
        #expect(buffer.samples.first?.thermalLevel == .serious)
        #expect(buffer.samples.first?.cpuTemperature == 71.2)
    }
}
