import Darwin
import Foundation
import Testing
@testable import MacPulse

@Suite("WorkloadAggregator")
struct WorkloadAggregatorTests {
    private let at = Date(timeIntervalSince1970: 1_800_000_000)

    private func observation(
        pid: Int32,
        start: UInt64,
        name: String,
        exe: String? = nil,
        ppid: Int32 = 1
    ) -> ProcessObservation {
        ProcessObservation(
            pid: pid,
            ppid: ppid,
            startTimeMicros: start,
            name: name,
            executablePath: nil,
            executableName: exe ?? name,
            uid: getuid()
        )
    }

    private func attribution(
        group: WorkloadGroupID,
        confidence: AttributionConfidence = .inferred,
        role: String,
        isRoot: Bool = false,
        parentID: ProcessIdentity? = nil
    ) -> ProcessAttribution {
        ProcessAttribution(
            group: group,
            confidence: confidence,
            role: role,
            reason: "fixture",
            isRoot: isRoot,
            parentID: parentID
        )
    }

    private func freshCPU(_ value: Double) -> MetricReading<Double> {
        .available(value, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: at)
    }

    private func freshFootprint(_ value: UInt64) -> MetricReading<UInt64> {
        .available(value, unit: "bytes", source: "fixture", capturedAt: at)
    }

    private func unavailableCPU(_ reason: MetricUnavailableReason = .warmingUp) -> MetricReading<Double> {
        .unavailable(reason, unit: OverviewEngine.cpuUnit, source: "fixture")
    }

    private func unavailableFootprint(_ reason: MetricUnavailableReason = .permissionDenied) -> MetricReading<UInt64> {
        .unavailable(reason, unit: "bytes", source: "fixture")
    }

    private func readings(
        _ cpu: MetricReading<Double>,
        _ footprint: MetricReading<UInt64>
    ) -> ProcessProcessReadings {
        ProcessProcessReadings(cpu: cpu, footprint: footprint)
    }

    private func indexed(
        _ observations: [ProcessObservation]
    ) -> [ProcessIdentity: ProcessObservation] {
        Dictionary(uniqueKeysWithValues: observations.map { ($0.identity, $0) })
    }

    private func group(_ id: WorkloadGroupID, in snapshot: WorkloadSnapshot) -> WorkloadUsage {
        snapshot.workloads.first { $0.id == id }!
    }

    @Test("Mỗi tiến trình một nhóm, tổng/coverage đúng và parentID khác nhóm bị bỏ")
    func singleOwnershipCoverageAndGroupOrder() {
        let root = observation(pid: 100, start: 100, name: "Xcode", exe: "Xcode")
        let compiler = observation(pid: 101, start: 200, name: "swift-frontend", exe: "swift-frontend", ppid: 100)
        let staleChild = observation(pid: 102, start: 300, name: "swiftc", exe: "swiftc", ppid: 100)
        let sharedLSP = observation(pid: 103, start: 400, name: "sourcekit-lsp", exe: "sourcekit-lsp")
        let orphan = ProcessIdentity(pid: 104, startTimeMicros: 500)

        let attributions: [ProcessIdentity: ProcessAttribution] = [
            root.identity: attribution(group: .tool(.xcode), confidence: .exact, role: "Xcode", isRoot: true),
            compiler.identity: attribution(group: .tool(.xcode), role: "Swift compiler", parentID: root.identity),
            staleChild.identity: attribution(group: .tool(.xcode), role: "Swift toolchain", parentID: root.identity),
            sharedLSP.identity: attribution(group: .shared, confidence: .shared, role: "SourceKit-LSP", parentID: root.identity),
            orphan: attribution(group: .unattributed, confidence: .unknown, role: "Runtime · python3"),
        ]
        let observations: [ProcessObservation] = [root, compiler, staleChild, sharedLSP]
        let processReadings: [ProcessIdentity: ProcessProcessReadings] = [
            root.identity: readings(freshCPU(120), freshFootprint(2_000)),
            compiler.identity: readings(unavailableCPU(.warmingUp), unavailableFootprint(.permissionDenied)),
            staleChild.identity: readings(
                .stale(30, unit: OverviewEngine.cpuUnit, source: "fixture", lastSuccessfulAt: at.addingTimeInterval(-8), reason: .sampleExpired),
                freshFootprint(500)
            ),
            sharedLSP.identity: readings(
                .stale(10, unit: OverviewEngine.cpuUnit, source: "fixture", lastSuccessfulAt: at.addingTimeInterval(-8), reason: .sampleExpired),
                .stale(200, unit: "bytes", source: "fixture", lastSuccessfulAt: at.addingTimeInterval(-8), reason: .sampleExpired)
            ),
        ]

        let snapshot = WorkloadAggregator.build(
            attributions: attributions,
            observations: indexed(observations),
            readings: processReadings,
            capturedAt: at
        )

        #expect(snapshot.workloads.map(\.id) == WorkloadGroupID.allGroups)
        #expect(snapshot.workloads.map(\.id) == [
            .tool(.xcode), .tool(.simulator), .tool(.vsCode), .tool(.codex), .shared, .unattributed,
        ])

        let xcode = group(.tool(.xcode), in: snapshot)
        #expect(xcode.members.map(\.pid) == [100, 101, 102])
        #expect(xcode.members.map(\.depth) == [0, 1, 1])
        #expect(xcode.members.map(\.parentID) == [nil, root.identity, root.identity])
        #expect(xcode.coverage == WorkloadCoverage(measuredCPU: 1, measuredFootprint: 2, total: 3))
        #expect(xcode.cpu.availability == .estimated)
        #expect(xcode.cpu.value == 120)
        #expect(xcode.footprint.availability == .estimated)
        #expect(xcode.footprint.value == 2_500)
        #expect(xcode.capturedAt == at)
        #expect(xcode.aggregateConfidence == .exact)
        #expect(xcode.rootCount == 1)

        let shared = group(.shared, in: snapshot)
        #expect(shared.members.map(\.pid) == [103])
        // parentID trỏ sang nhóm xcode bị bỏ khi dựng cây.
        #expect(shared.members.first?.parentID == nil)
        #expect(shared.members.first?.depth == 0)
        #expect(shared.coverage == WorkloadCoverage(measuredCPU: 0, measuredFootprint: 0, total: 1))
        #expect(shared.cpu.unavailableReason == .sampleExpired)
        #expect(shared.footprint.unavailableReason == .sampleExpired)

        let unattributed = group(.unattributed, in: snapshot)
        #expect(unattributed.members.isEmpty)
        #expect(unattributed.coverage == .empty)
        #expect(unattributed.cpu.unavailableReason == .notCollected)
        #expect(unattributed.footprint.unavailableReason == .notCollected)
        #expect(unattributed.capturedAt == nil)

        // Không cộng trùng: mỗi identity xuất hiện đúng một lần trong toàn snapshot;
        // attribution không có observation bị bỏ.
        let allIDs = snapshot.allMembers.map(\.id)
        #expect(allIDs.count == 4)
        #expect(Set(allIDs).count == 4)
        #expect(!allIDs.contains(orphan))
        for usage in snapshot.workloads {
            for member in usage.members {
                #expect(member.parentID == nil || usage.members.contains { $0.id == member.parentID })
            }
        }
    }

    @Test("Sắp xếp cây: root trước, con sau cha, sort ổn định và depth tính lại")
    func treeOrderingAndDepth() {
        let root = observation(pid: 200, start: 100, name: "R")
        let childA = observation(pid: 210, start: 300, name: "A", ppid: 200)
        let childB = observation(pid: 190, start: 200, name: "B", ppid: 200)
        let grandchild = observation(pid: 220, start: 400, name: "G", ppid: 210)
        let orphan = observation(pid: 230, start: 500, name: "O")
        let missingParent = ProcessIdentity(pid: 999, startTimeMicros: 1)

        let attributions: [ProcessIdentity: ProcessAttribution] = [
            root.identity: attribution(group: .tool(.xcode), confidence: .exact, role: "ZRoot", isRoot: true),
            childA.identity: attribution(group: .tool(.xcode), role: "AChild", parentID: root.identity),
            childB.identity: attribution(group: .tool(.xcode), role: "BChild", parentID: root.identity),
            grandchild.identity: attribution(group: .tool(.xcode), role: "AGrand", parentID: childA.identity),
            orphan.identity: attribution(group: .tool(.xcode), role: "Orphan", parentID: missingParent),
        ]
        let observations = [grandchild, childB, root, orphan, childA]
        let readings: [ProcessIdentity: ProcessProcessReadings] = [
            root.identity: readings(freshCPU(10), freshFootprint(100)),
            childA.identity: readings(freshCPU(20), freshFootprint(200)),
            childB.identity: readings(freshCPU(30), freshFootprint(300)),
            grandchild.identity: readings(freshCPU(40), freshFootprint(400)),
            orphan.identity: readings(freshCPU(50), freshFootprint(500)),
        ]

        let snapshot = WorkloadAggregator.build(
            attributions: attributions,
            observations: indexed(observations),
            readings: readings,
            capturedAt: at
        )
        let xcode = group(.tool(.xcode), in: snapshot)

        #expect(xcode.members.map(\.pid) == [200, 210, 220, 190, 230])
        #expect(xcode.members.map(\.role) == ["ZRoot", "AChild", "AGrand", "BChild", "Orphan"])
        #expect(xcode.members.map(\.depth) == [0, 1, 2, 1, 0])
        #expect(xcode.members.map(\.parentID) == [
            nil, root.identity, childA.identity, root.identity, nil,
        ])
        #expect(xcode.coverage == WorkloadCoverage(measuredCPU: 5, measuredFootprint: 5, total: 5))
        #expect(xcode.cpu.availability == .available)
        #expect(xcode.cpu.value == 150)
        #expect(xcode.footprint.availability == .estimated)
        #expect(xcode.footprint.value == 1_500)
    }

    @Test("Dữ liệu fixture có vòng parent vẫn giữ mọi thành viên một lần, không treo")
    func cycleSafety() {
        let first = observation(pid: 300, start: 100, name: "A")
        let second = observation(pid: 301, start: 200, name: "B")
        let selfParent = observation(pid: 302, start: 300, name: "C")

        let attributions: [ProcessIdentity: ProcessAttribution] = [
            first.identity: attribution(group: .tool(.xcode), role: "A", parentID: second.identity),
            second.identity: attribution(group: .tool(.xcode), role: "B", parentID: first.identity),
            selfParent.identity: attribution(group: .tool(.xcode), role: "C", parentID: selfParent.identity),
        ]
        let readings: [ProcessIdentity: ProcessProcessReadings] = [
            first.identity: readings(freshCPU(5), freshFootprint(50)),
            second.identity: readings(freshCPU(7), freshFootprint(70)),
            selfParent.identity: readings(freshCPU(11), freshFootprint(110)),
        ]

        let snapshot = WorkloadAggregator.build(
            attributions: attributions,
            observations: indexed([first, second, selfParent]),
            readings: readings,
            capturedAt: at
        )
        let xcode = group(.tool(.xcode), in: snapshot)

        #expect(xcode.members.count == 3)
        #expect(Set(xcode.members.map(\.id)) == [first.identity, second.identity, selfParent.identity])
        #expect(xcode.cpu.value == 23)
        #expect(xcode.coverage == WorkloadCoverage(measuredCPU: 3, measuredFootprint: 3, total: 3))

        let selfMember = xcode.members.first { $0.id == selfParent.identity }
        #expect(selfMember?.parentID == nil)
        #expect(selfMember?.depth == 0)

        let cyclic = xcode.members.filter { $0.id != selfParent.identity }
        #expect(Set(cyclic.map(\.depth)) == [0, 1])
        for member in cyclic where member.depth == 0 {
            #expect(member.parentID == nil)
        }
        for member in cyclic where member.depth == 1 {
            #expect(member.parentID != nil)
            #expect(cyclic.contains { $0.id == member.parentID })
        }
    }

    @Test("Thiếu readings dùng unavailable; toàn bộ nhóm trống có capturedAt nil")
    func missingReadingsAndEmptySnapshot() {
        let root = observation(pid: 400, start: 100, name: "Xcode")
        let child = observation(pid: 401, start: 200, name: "swift-frontend", ppid: 400)
        let attributions: [ProcessIdentity: ProcessAttribution] = [
            root.identity: attribution(group: .tool(.xcode), confidence: .exact, role: "Xcode", isRoot: true),
            child.identity: attribution(group: .tool(.xcode), role: "Swift compiler", parentID: root.identity),
        ]
        let partialReadings: [ProcessIdentity: ProcessProcessReadings] = [
            child.identity: readings(unavailableCPU(.permissionDenied), unavailableFootprint(.permissionDenied)),
        ]

        let snapshot = WorkloadAggregator.build(
            attributions: attributions,
            observations: indexed([root, child]),
            readings: partialReadings,
            capturedAt: at
        )
        let xcode = group(.tool(.xcode), in: snapshot)
        #expect(xcode.coverage == WorkloadCoverage(measuredCPU: 0, measuredFootprint: 0, total: 2))
        #expect(xcode.cpu.unavailableReason == .readFailed)
        #expect(xcode.footprint.unavailableReason == .readFailed)
        #expect(xcode.capturedAt == at)

        let empty = WorkloadAggregator.build(
            attributions: [:], observations: [:], readings: [:], capturedAt: at
        )
        #expect(empty.workloads.count == WorkloadGroupID.allGroups.count)
        for usage in empty.workloads {
            #expect(usage.members.isEmpty)
            #expect(usage.coverage == .empty)
            #expect(usage.cpu.unavailableReason == .notCollected)
            #expect(usage.footprint.unavailableReason == .notCollected)
            #expect(usage.capturedAt == nil)
        }
        #expect(empty.allMembers.isEmpty)
        #expect(empty.activeWorkloads.isEmpty)
        #expect(empty.visibleNonToolGroups.isEmpty)
    }
}
