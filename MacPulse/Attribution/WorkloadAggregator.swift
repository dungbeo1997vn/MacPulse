import Foundation

/// Metric của một tiến trình trong workload snapshot.
struct ProcessProcessReadings: Sendable, Equatable {
    let cpu: MetricReading<Double>
    let footprint: MetricReading<UInt64>
}

/// Dựng `WorkloadSnapshot` từ kết quả phân nhóm và metric từng tiến trình.
/// Thuần, không I/O; đảm bảo mỗi tiến trình chỉ xuất hiện một lần và mọi
/// parentID chỉ trỏ tới thành viên cùng nhóm còn trong snapshot.
enum WorkloadAggregator {
    static func build(
        attributions: [ProcessIdentity: ProcessAttribution],
        observations: [ProcessIdentity: ProcessObservation],
        readings: [ProcessIdentity: ProcessProcessReadings],
        capturedAt: Date
    ) -> WorkloadSnapshot {
        var grouped: [WorkloadGroupID: [WorkloadProcess]] = [:]

        for (identity, attribution) in attributions {
            guard let observation = observations[identity] else { continue }
            let reading = readings[identity] ?? ProcessProcessReadings(
                cpu: .unavailable(.readFailed, unit: OverviewEngine.cpuUnit, source: ProcessUsageReader.source),
                footprint: .unavailable(.readFailed, unit: "bytes", source: ProcessUsageReader.source)
            )
            let member = WorkloadProcess(
                id: identity,
                pid: identity.pid,
                name: WorkloadAttributor.sanitized(observation.name, maxLength: 64),
                executableName: observation.executableName.map {
                    WorkloadAttributor.sanitized($0, maxLength: 64)
                },
                role: attribution.role,
                confidence: attribution.confidence,
                reason: attribution.reason,
                isRoot: attribution.isRoot,
                parentID: attribution.parentID,
                depth: 0,
                cpu: reading.cpu,
                footprint: reading.footprint
            )
            grouped[attribution.group, default: []].append(member)
        }

        let workloads = WorkloadGroupID.allGroups.map { group -> WorkloadUsage in
            let rawMembers = grouped[group] ?? []
            let members = orderedMembers(rawMembers)
            return makeUsage(
                group: group,
                members: members,
                capturedAt: capturedAt
            )
        }

        return WorkloadSnapshot(capturedAt: capturedAt, workloads: workloads)
    }

    /// Sắp xếp cây tiền thứ tự (root trước, con ngay sau cha) và tính depth.
    /// Chỉ giữ parentID trỏ tới thành viên cùng nhóm; cha mất, khác nhóm hoặc
    /// tạo vòng lặp thì thành viên đứng riêng ở gốc cây.
    private static func orderedMembers(_ members: [WorkloadProcess]) -> [WorkloadProcess] {
        let memberIDs = Set(members.map(\.id))
        var parents: [ProcessIdentity: ProcessIdentity] = [:]

        for member in members {
            guard let parentID = member.parentID,
                  parentID != member.id,
                  memberIDs.contains(parentID) else { continue }
            var cursor: ProcessIdentity? = parentID
            var seen = Set<ProcessIdentity>()
            var createsCycle = false
            while let current = cursor, seen.insert(current).inserted {
                if current == member.id {
                    createsCycle = true
                    break
                }
                cursor = parents[current]
            }
            guard !createsCycle else { continue }
            parents[member.id] = parentID
        }

        var children: [ProcessIdentity: [WorkloadProcess]] = [:]
        var roots: [WorkloadProcess] = []
        for member in members {
            if let parentID = parents[member.id] {
                children[parentID, default: []].append(member)
            } else {
                roots.append(member)
            }
        }

        let comparator: (WorkloadProcess, WorkloadProcess) -> Bool = { left, right in
            if left.isRoot != right.isRoot { return left.isRoot && !right.isRoot }
            let byRole = left.role.localizedStandardCompare(right.role)
            if byRole != .orderedSame { return byRole == .orderedAscending }
            let byName = left.name.localizedStandardCompare(right.name)
            if byName != .orderedSame { return byName == .orderedAscending }
            return left.pid < right.pid
        }

        roots.sort(by: comparator)
        for key in children.keys {
            children[key]?.sort(by: comparator)
        }

        var ordered: [WorkloadProcess] = []
        var visited = Set<ProcessIdentity>()

        func visit(_ member: WorkloadProcess) {
            guard visited.insert(member.id).inserted else { return }
            let depth = depth(of: member.id, parents: parents)
            ordered.append(WorkloadProcess(
                id: member.id, pid: member.pid, name: member.name,
                executableName: member.executableName, role: member.role,
                confidence: member.confidence, reason: member.reason,
                isRoot: member.isRoot, parentID: parents[member.id], depth: depth,
                cpu: member.cpu, footprint: member.footprint
            ))
            for child in children[member.id] ?? [] {
                visit(child)
            }
        }

        for root in roots { visit(root) }
        // Phòng trường hợp dữ liệu fixture có vòng parent; vẫn không mất thành viên.
        for member in members.sorted(by: comparator) where !visited.contains(member.id) {
            visit(member)
        }
        return ordered
    }

    private static func depth(
        of identity: ProcessIdentity,
        parents: [ProcessIdentity: ProcessIdentity]
    ) -> Int {
        var depth = 0
        var current = identity
        var seen = Set<ProcessIdentity>()
        while let parent = parents[current], seen.insert(current).inserted {
            depth += 1
            current = parent
            if depth > 128 { break }
        }
        return depth
    }

    private static func makeUsage(
        group: WorkloadGroupID,
        members: [WorkloadProcess],
        capturedAt: Date
    ) -> WorkloadUsage {
        let total = members.count
        let cpuMeasured = members.filter { $0.cpu.hasFreshValue && $0.cpu.value != nil }
        let footprintMeasured = members.filter { $0.footprint.hasFreshValue && $0.footprint.value != nil }

        let coverage = WorkloadCoverage(
            measuredCPU: cpuMeasured.count,
            measuredFootprint: footprintMeasured.count,
            total: total
        )

        let cpu: MetricReading<Double>
        let footprint: MetricReading<UInt64>

        if total == 0 {
            cpu = .unavailable(.notCollected, unit: OverviewEngine.cpuUnit, source: aggregateCPUSource)
            footprint = .unavailable(.notCollected, unit: "bytes", source: ProcessUsageReader.source)
        } else {
            if cpuMeasured.isEmpty {
                let reason = members.compactMap { $0.cpu.unavailableReason }.first ?? .readFailed
                cpu = .unavailable(reason, unit: OverviewEngine.cpuUnit, source: aggregateCPUSource)
            } else {
                let sum = cpuMeasured.compactMap { $0.cpu.value }.reduce(0, +)
                let source = "Total \(cpuMeasured.count)/\(total) processes · \(ProcessUsageReader.source)"
                if cpuMeasured.count == total {
                    cpu = .available(sum, unit: OverviewEngine.cpuUnit, source: source, capturedAt: capturedAt)
                } else {
                    cpu = .estimated(sum, unit: OverviewEngine.cpuUnit, source: source, capturedAt: capturedAt)
                }
            }

            if footprintMeasured.isEmpty {
                let reason = members.compactMap { $0.footprint.unavailableReason }.first ?? .readFailed
                footprint = .unavailable(reason, unit: "bytes", source: ProcessUsageReader.source)
            } else {
                let sum = footprintMeasured.compactMap { $0.footprint.value }.reduce(0, +)
                footprint = .estimated(
                    sum,
                    unit: "bytes",
                    source: "Estimated total \(footprintMeasured.count)/\(total) processes · \(ProcessUsageReader.source)",
                    capturedAt: capturedAt
                )
            }
        }

        return WorkloadUsage(
            id: group,
            title: group.title,
            members: members,
            cpu: cpu,
            footprint: footprint,
            coverage: coverage,
            capturedAt: total == 0 ? nil : capturedAt
        )
    }

    static let aggregateCPUSource = "Member process CPU total · \(ProcessUsageReader.source)"
}
