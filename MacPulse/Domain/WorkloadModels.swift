import Foundation

/// Danh tính tiến trình lấy từ `proc_pidinfo(PROC_PIDTBSDINFO)`:
/// PID + thời điểm khởi chạy theo µs từ epoch. Dùng để không nhầm tiến trình
/// mới khi PID được tái sử dụng giữa hai lượt quét.
struct ProcessIdentity: Hashable, Sendable {
    let pid: Int32
    let startTimeMicros: UInt64
}

/// Bốn adapter P0 của M3. Thứ tự cũng là thứ tự hiển thị trên Workloads.
enum WorkloadFamily: String, CaseIterable, Sendable, Hashable, Identifiable {
    case xcode = "Xcode"
    case simulator = "Simulator"
    case vsCode = "VS Code"
    case codex = "Codex CLI"

    var id: String { rawValue }
    var title: String { rawValue }

    var symbolName: String {
        switch self {
        case .xcode: return "hammer"
        case .simulator: return "iphone"
        case .vsCode: return "chevron.left.forwardslash.chevron.right"
        case .codex: return "terminal"
        }
    }
}

/// Nhóm sở hữu một tiến trình. Mỗi tiến trình có đúng một nhóm chính.
enum WorkloadGroupID: Hashable, Sendable {
    case tool(WorkloadFamily)
    case shared
    case unattributed

    static let allGroups: [WorkloadGroupID] =
        WorkloadFamily.allCases.map { .tool($0) } + [.shared, .unattributed]

    var title: String {
        switch self {
        case .tool(let family): return family.title
        case .shared: return "Shared"
        case .unattributed: return "Unattributed"
        }
    }

    var family: WorkloadFamily? {
        if case .tool(let family) = self { return family }
        return nil
    }

    var isTool: Bool {
        family != nil
    }
}

/// Mức bằng chứng của việc gán một tiến trình vào nhóm.
enum AttributionConfidence: String, Sendable, Hashable, CaseIterable {
    /// Nhận dạng trực tiếp root (bundle ID hoặc executable chuyên biệt).
    case exact
    /// Có bằng chứng gián tiếp hợp lệ (ancestry, helper, dấu hiệu tool).
    case inferred
    /// Nhiều chủ thể khả dĩ hoặc daemon dùng chung; không gán cho một instance.
    case shared
    /// Tiến trình liên quan dev nhưng thiếu bằng chứng chủ sở hữu.
    case unknown

    var label: String {
        switch self {
        case .exact: return "Exact"
        case .inferred: return "Inferred"
        case .shared: return "Shared"
        case .unknown: return "Unknown"
        }
    }

    var detail: String {
        switch self {
        case .exact: return "exact · direct match"
        case .inferred: return "inferred · ancestry or tool signal"
        case .shared: return "shared · multiple possible owners"
        case .unknown: return "unknown · insufficient evidence"
        }
    }
}

/// Coverage riêng cho từng metric của một nhóm.
struct WorkloadCoverage: Sendable, Equatable {
    let measuredCPU: Int
    let measuredFootprint: Int
    let total: Int

    var isCPUComplete: Bool { total > 0 && measuredCPU == total }
    var isFootprintComplete: Bool { total > 0 && measuredFootprint == total }

    var cpuText: String { "\(measuredCPU)/\(total)" }
    var footprintText: String { "\(measuredFootprint)/\(total)" }

    static let empty = WorkloadCoverage(measuredCPU: 0, measuredFootprint: 0, total: 0)
}

/// Một tiến trình đã được phân nhóm. Không chứa argv, environment, cwd
/// hay đường dẫn đầy đủ; chỉ giữ tên/định danh và bằng chứng đã phân loại.
struct WorkloadProcess: Sendable, Equatable, Identifiable {
    let id: ProcessIdentity
    let pid: Int32
    let name: String
    let executableName: String?
    let role: String
    let confidence: AttributionConfidence
    let reason: String
    let isRoot: Bool
    let parentID: ProcessIdentity?
    let depth: Int
    let cpu: MetricReading<Double>
    let footprint: MetricReading<UInt64>

    func markingStale() -> WorkloadProcess {
        WorkloadProcess(
            id: id, pid: pid, name: name, executableName: executableName,
            role: role, confidence: confidence, reason: reason, isRoot: isRoot,
            parentID: parentID, depth: depth,
            cpu: cpu.markingStale(), footprint: footprint.markingStale()
        )
    }

    /// Dòng phụ dưới tên: PID và tên tiến trình nếu khác role.
    var secondaryLabel: String {
        if let executableName, !executableName.isEmpty, executableName != role {
            return "PID \(pid) · \(executableName)"
        }
        if !name.isEmpty, name != role {
            return "PID \(pid) · \(name)"
        }
        return "PID \(pid)"
    }
}

/// Một nhóm workload đã tính tổng và coverage.
struct WorkloadUsage: Sendable, Equatable, Identifiable {
    let id: WorkloadGroupID
    let title: String
    let members: [WorkloadProcess]
    let cpu: MetricReading<Double>
    let footprint: MetricReading<UInt64>
    let coverage: WorkloadCoverage
    let capturedAt: Date?

    var hasMembers: Bool { !members.isEmpty }

    /// Mức bằng chứng tổng của nhóm: ưu tiên exact > inferred > shared > unknown.
    var aggregateConfidence: AttributionConfidence? {
        guard hasMembers else { return nil }
        if members.contains(where: { $0.confidence == .exact }) { return .exact }
        if members.contains(where: { $0.confidence == .inferred }) { return .inferred }
        if members.contains(where: { $0.confidence == .shared }) { return .shared }
        return .unknown
    }

    var rootCount: Int {
        members.lazy.filter(\.isRoot).count
    }

    func markingStale() -> WorkloadUsage {
        WorkloadUsage(
            id: id, title: title,
            members: members.map { $0.markingStale() },
            cpu: cpu.markingStale(),
            footprint: footprint.markingStale(),
            coverage: coverage,
            capturedAt: capturedAt
        )
    }
}

/// Kết quả một lượt quét workload. Luôn có bốn nhóm adapter P0; Shared và
/// Unattributed chỉ có mặt trong `workloads` với thành viên rỗng nếu không có.
struct WorkloadSnapshot: Sendable, Equatable {
    let capturedAt: Date
    let workloads: [WorkloadUsage]

    var activeWorkloads: [WorkloadUsage] {
        workloads.filter { $0.id.isTool && $0.hasMembers }
    }

    var visibleNonToolGroups: [WorkloadUsage] {
        workloads.filter { !$0.id.isTool && $0.hasMembers }
    }

    var allMembers: [WorkloadProcess] {
        workloads.flatMap(\.members)
    }

    var hasStaleReadings: Bool {
        workloads.contains { group in
            if case .stale = group.cpu.availability { return true }
            if case .stale = group.footprint.availability { return true }
            return false
        }
    }

    func markingStale() -> WorkloadSnapshot {
        WorkloadSnapshot(
            capturedAt: capturedAt,
            workloads: workloads.map { $0.markingStale() }
        )
    }
}
