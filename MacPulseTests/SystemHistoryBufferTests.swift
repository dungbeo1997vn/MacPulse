import Foundation
import Testing
@testable import MacPulse

@Suite("SystemHistoryBuffer")
struct SystemHistoryBufferTests {
    private let baseDate = Date(timeIntervalSince1970: 1_800_000_000)
    private let baseInstant = ContinuousClock().now

    private func instant(_ seconds: Double) -> ContinuousClock.Instant {
        baseInstant + .seconds(seconds)
    }

    private func date(_ seconds: Double) -> Date {
        baseDate.addingTimeInterval(seconds)
    }

    private func usage(_ group: WorkloadGroupID, cpu: MetricReading<Double>, footprint: MetricReading<UInt64>) -> WorkloadUsage {
        let process = WorkloadProcess(
            id: ProcessIdentity(pid: 100, startTimeMicros: 100),
            pid: 100, name: "proc", executableName: "proc", role: "proc",
            confidence: .exact, reason: "fixture", isRoot: true, parentID: nil, depth: 0,
            cpu: cpu, footprint: footprint
        )
        return WorkloadUsage(
            id: group, title: group.title, members: [process], cpu: cpu, footprint: footprint,
            coverage: WorkloadCoverage(measuredCPU: 1, measuredFootprint: 1, total: 1),
            capturedAt: baseDate
        )
    }

    private func append(
        _ buffer: inout SystemHistoryBuffer,
        at seconds: Double,
        cpu: Double? = 40,
        window: Duration = .seconds(300),
        maximumGap: Duration = .seconds(15),
        maximumPoints: Int = 300,
        workloads: WorkloadSnapshot? = nil
    ) {
        _ = buffer.append(
            instant: instant(seconds),
            date: date(seconds),
            cpuBusy: cpu,
            pressure: .normal,
            swapUsedBytes: 0,
            workloads: workloads,
            window: window,
            maximumGap: maximumGap,
            maximumPoints: maximumPoints
        )
    }

    @Test("Cắt cửa sổ theo thời gian và giới hạn cứng số điểm")
    func pruningByWindowAndCount() {
        var buffer = SystemHistoryBuffer()
        for second in stride(from: 0.0, through: 120.0, by: 30.0) {
            append(&buffer, at: second, window: .seconds(60))
        }
        #expect(buffer.samples.map { Int($0.date.timeIntervalSince(baseDate)) } == [60, 90, 120])

        var capped = SystemHistoryBuffer()
        for second in stride(from: 0.0, through: 40.0, by: 10.0) {
            append(&capped, at: second, maximumPoints: 3)
        }
        #expect(capped.samples.count == 3)
        #expect(capped.samples.map(\.sequence) == [2, 3, 4])
    }

    @Test("Gap lớn và breakSegment tạo đoạn mới cho chart")
    func gapBreaksSegment() {
        var buffer = SystemHistoryBuffer()
        append(&buffer, at: 0)
        append(&buffer, at: 10)
        append(&buffer, at: 40) // gap 30 giây > 15 giây
        #expect(buffer.samples.map(\.segment) == [0, 0, 1])

        buffer.breakSegment()
        append(&buffer, at: 50)
        #expect(buffer.samples.last?.segment == 2)
    }

    @Test("Chỉ lưu workload có thành viên; giá trị thiếu giữ nil")
    func workloadPointsStoredBounded() {
        let fresh = usage(
            .tool(.xcode),
            cpu: .available(80, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: baseDate),
            footprint: .available(300, unit: "bytes", source: "fixture", capturedAt: baseDate)
        )
        let missing = usage(
            .tool(.simulator),
            cpu: .unavailable(.warmingUp, unit: OverviewEngine.cpuUnit, source: "fixture"),
            footprint: .unavailable(.warmingUp, unit: "bytes", source: "fixture")
        )
        let empty = WorkloadUsage(
            id: .tool(.vsCode), title: "VS Code", members: [],
            cpu: .unavailable(.notCollected, unit: OverviewEngine.cpuUnit, source: "fixture"),
            footprint: .unavailable(.notCollected, unit: "bytes", source: "fixture"),
            coverage: .empty, capturedAt: nil
        )
        let snapshot = WorkloadSnapshot(capturedAt: baseDate, workloads: [fresh, missing, empty])

        var buffer = SystemHistoryBuffer()
        append(&buffer, at: 0, workloads: snapshot)

        let points = buffer.samples.first?.workloads ?? []
        #expect(points.map(\.groupID) == [.tool(.xcode), .tool(.simulator)])
        #expect(points.first?.cpuPercent == 80)
        #expect(points.last?.cpuPercent == nil)
        #expect(points.last?.footprintBytes == nil)
        #expect(buffer.workloadPoints(near: date(600)).map(\.groupID) == points.map(\.groupID))
    }

    @Test("Mẫu thiếu số liệu giữ nil thay vì điền 0")
    func missingValuesStayNil() {
        var buffer = SystemHistoryBuffer()
        append(&buffer, at: 0, cpu: nil)
        #expect(buffer.samples.first?.cpuBusy == nil)
        #expect(buffer.samples.first?.pressure == .normal)
    }
}
