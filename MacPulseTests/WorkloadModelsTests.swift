import Foundation
import Testing
@testable import MacPulse

@Suite("WorkloadModels")
struct WorkloadModelsTests {
    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    private func process(
        pid: Int32,
        confidence: AttributionConfidence,
        isRoot: Bool = false,
        cpu: MetricReading<Double>? = nil,
        footprint: MetricReading<UInt64>? = nil
    ) -> WorkloadProcess {
        WorkloadProcess(
            id: ProcessIdentity(pid: pid, startTimeMicros: UInt64(pid) * 100),
            pid: pid,
            name: "Process \(pid)",
            executableName: "proc",
            role: "Role",
            confidence: confidence,
            reason: "fixture",
            isRoot: isRoot,
            parentID: nil,
            depth: 0,
            cpu: cpu ?? .available(5, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: at),
            footprint: footprint ?? .available(100, unit: "bytes", source: "fixture", capturedAt: at)
        )
    }

    private func usage(_ id: WorkloadGroupID, members: [WorkloadProcess]) -> WorkloadUsage {
        WorkloadUsage(
            id: id,
            title: id.title,
            members: members,
            cpu: .available(5, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: at),
            footprint: .available(100, unit: "bytes", source: "fixture", capturedAt: at),
            coverage: WorkloadCoverage(measuredCPU: members.count, measuredFootprint: members.count, total: members.count),
            capturedAt: members.isEmpty ? nil : at
        )
    }

    @Test("aggregateConfidence ưu tiên exact > inferred > shared > unknown")
    func aggregateConfidencePriority() {
        #expect(usage(.tool(.xcode), members: []).aggregateConfidence == nil)
        #expect(usage(.tool(.xcode), members: [process(pid: 1, confidence: .unknown)]).aggregateConfidence == .unknown)
        #expect(usage(.tool(.xcode), members: [
            process(pid: 1, confidence: .unknown),
            process(pid: 2, confidence: .shared),
        ]).aggregateConfidence == .shared)
        #expect(usage(.tool(.xcode), members: [
            process(pid: 1, confidence: .shared),
            process(pid: 2, confidence: .inferred),
        ]).aggregateConfidence == .inferred)
        #expect(usage(.tool(.xcode), members: [
            process(pid: 1, confidence: .inferred),
            process(pid: 2, confidence: .exact),
        ]).aggregateConfidence == .exact)
    }

    @Test("rootCount và coverage theo metric tính đúng")
    func rootCountAndCoverage() {
        let usage = usage(.tool(.xcode), members: [
            process(pid: 1, confidence: .exact, isRoot: true),
            process(pid: 2, confidence: .inferred, isRoot: false),
            process(pid: 3, confidence: .inferred, isRoot: true),
        ])
        #expect(usage.rootCount == 2)
        #expect(usage.hasMembers)
        #expect(usage.coverage.isCPUComplete)
        #expect(usage.coverage.isFootprintComplete)
        #expect(usage.coverage.cpuText == "3/3")
        #expect(usage.coverage.footprintText == "3/3")

        let partial = WorkloadCoverage(measuredCPU: 1, measuredFootprint: 2, total: 3)
        #expect(!partial.isCPUComplete)
        #expect(!partial.isFootprintComplete)
        #expect(partial.cpuText == "1/3")
        #expect(partial.footprintText == "2/3")

        let empty = WorkloadCoverage(measuredCPU: 0, measuredFootprint: 0, total: 0)
        #expect(!empty.isCPUComplete)
        #expect(!empty.isFootprintComplete)
    }

    @Test("markingStale giữ giá trị gốc/timestamp và đặt trạng thái stale")
    func markingStalePreservesValues() {
        let member = process(pid: 1, confidence: .exact, isRoot: true)
        let original = usage(.tool(.xcode), members: [member])

        let stale = original.markingStale()
        #expect(stale.id == original.id)
        #expect(stale.title == original.title)
        #expect(stale.capturedAt == original.capturedAt)
        #expect(stale.coverage == original.coverage)
        #expect(stale.cpu.availability == .stale(reason: .sampleExpired))
        #expect(stale.cpu.value == 5)
        #expect(stale.cpu.capturedAt == at)
        #expect(stale.footprint.availability == .stale(reason: .sampleExpired))
        #expect(stale.footprint.value == 100)
        #expect(stale.members.first?.cpu.availability == .stale(reason: .sampleExpired))
        #expect(stale.members.first?.cpu.value == 5)
        #expect(stale.members.first?.footprint.availability == .stale(reason: .sampleExpired))
    }

    @Test("WorkloadSnapshot lọc nhóm có thành viên và phát hiện stale")
    func snapshotFiltersAndStaleFlag() {
        let snapshot = WorkloadSnapshot(
            capturedAt: at,
            workloads: [
                usage(.tool(.xcode), members: [process(pid: 1, confidence: .exact)]),
                usage(.tool(.simulator), members: []),
                usage(.tool(.vsCode), members: []),
                usage(.tool(.codex), members: [process(pid: 2, confidence: .inferred)]),
                usage(.shared, members: [process(pid: 3, confidence: .shared)]),
                usage(.unattributed, members: []),
            ]
        )

        #expect(snapshot.activeWorkloads.map(\.id) == [.tool(.xcode), .tool(.codex)])
        #expect(snapshot.visibleNonToolGroups.map(\.id) == [.shared])
        #expect(snapshot.allMembers.map(\.pid) == [1, 2, 3])
        #expect(!snapshot.hasStaleReadings)

        let stale = snapshot.markingStale()
        #expect(stale.hasStaleReadings)
        #expect(stale.capturedAt == at)
        #expect(stale.allMembers.allSatisfy {
            $0.cpu.availability == .stale(reason: .sampleExpired)
                && $0.footprint.availability == .stale(reason: .sampleExpired)
        })
    }
}
