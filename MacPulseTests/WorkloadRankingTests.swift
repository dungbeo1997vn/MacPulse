import Foundation
import Testing
@testable import MacPulse

@Suite("WorkloadRanking")
struct WorkloadRankingTests {
    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    private func member(_ pid: Int32) -> WorkloadProcess {
        WorkloadProcess(
            id: ProcessIdentity(pid: pid, startTimeMicros: UInt64(pid) * 100),
            pid: pid,
            name: "Process \(pid)",
            executableName: "proc",
            role: "Role",
            confidence: .exact,
            reason: "fixture",
            isRoot: true,
            parentID: nil,
            depth: 0,
            cpu: .available(1, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: at),
            footprint: .available(1, unit: "bytes", source: "fixture", capturedAt: at)
        )
    }

    private func usage(
        _ id: WorkloadGroupID,
        cpu: MetricReading<Double>,
        footprint: MetricReading<UInt64>,
        hasMembers: Bool = true
    ) -> WorkloadUsage {
        let members = hasMembers ? [member(Int32(id.title.hashValue & 0xFFFF))] : []
        return WorkloadUsage(
            id: id,
            title: id.title,
            members: members,
            cpu: cpu,
            footprint: footprint,
            coverage: WorkloadCoverage(measuredCPU: 1, measuredFootprint: 1, total: 1),
            capturedAt: at
        )
    }

    private func cpu(_ value: Double) -> MetricReading<Double> {
        .available(value, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: at)
    }

    private func footprint(_ value: UInt64) -> MetricReading<UInt64> {
        .available(value, unit: "bytes", source: "fixture", capturedAt: at)
    }

    @Test("Xếp theo CPU tươi giảm dần, hòa thì footprint, số liệu cũ/thiếu xuống cuối")
    func rankingOrderAndFreshness() {
        let snapshot = WorkloadSnapshot(capturedAt: at, workloads: [
            usage(.tool(.xcode), cpu: cpu(50), footprint: footprint(1_000)),
            usage(.tool(.simulator), cpu: cpu(80), footprint: footprint(100)),
            usage(
                .tool(.vsCode),
                cpu: .stale(100, unit: OverviewEngine.cpuUnit, source: "fixture", lastSuccessfulAt: at.addingTimeInterval(-10), reason: .sampleExpired),
                footprint: footprint(10)
            ),
            usage(
                .tool(.codex),
                cpu: .unavailable(.warmingUp, unit: OverviewEngine.cpuUnit, source: "fixture"),
                footprint: footprint(5)
            ),
            usage(.shared, cpu: cpu(80), footprint: footprint(500)),
            usage(.unattributed, cpu: cpu(20), footprint: footprint(50)),
        ])

        #expect(WorkloadRanking.top(snapshot, limit: 6).map(\.id) == [
            .shared,
            .tool(.simulator),
            .tool(.xcode),
            .unattributed,
            .tool(.vsCode),
            .tool(.codex),
        ])
        #expect(WorkloadRanking.top(snapshot, limit: 3).map(\.id) == [
            .shared, .tool(.simulator), .tool(.xcode),
        ])
        #expect(WorkloadRanking.top(snapshot, limit: 1).map(\.id) == [.shared])
        #expect(WorkloadRanking.top(snapshot, limit: 10).count == 6)
    }

    @Test("Hòa cả CPU và footprint thì xếp theo title tăng dần")
    func tieBreaksByTitle() {
        let snapshot = WorkloadSnapshot(capturedAt: at, workloads: [
            usage(.tool(.xcode), cpu: cpu(10), footprint: footprint(100)),
            usage(.tool(.codex), cpu: cpu(10), footprint: footprint(100)),
        ])
        #expect(WorkloadRanking.top(snapshot, limit: 2).map(\.id) == [.tool(.codex), .tool(.xcode)])
    }

    @Test("Bỏ nhóm rỗng; nil snapshot hoặc limit không dương trả rỗng")
    func emptyAndInvalidInputs() {
        let snapshot = WorkloadSnapshot(capturedAt: at, workloads: [
            usage(.tool(.xcode), cpu: cpu(99), footprint: footprint(999), hasMembers: false),
            usage(.tool(.simulator), cpu: cpu(10), footprint: footprint(50)),
        ])
        #expect(WorkloadRanking.top(snapshot, limit: 5).map(\.id) == [.tool(.simulator)])
        #expect(WorkloadRanking.top(snapshot, limit: 0).isEmpty)
        #expect(WorkloadRanking.top(snapshot, limit: -2).isEmpty)
        #expect(WorkloadRanking.top(nil, limit: 5).isEmpty)
    }
}
