#if DEBUG
import Foundation

/// Fixture DEBUG cho Developer Workloads, top workload trên Overview và
/// hộp thoại Force Quit. Không được dùng trong đường chạy thật.
enum M3PreviewFixtures {
    static let at = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - Force Quit

    /// Service cho preview: mọi app GUI trong fixture M1 được coi là hợp lệ;
    /// `forceTerminate` chỉ đổi cờ trong bộ nhớ, không đụng tiến trình thật.
    @MainActor
    static let allowedForceQuitService: ForceQuitService = {
        let apps = M1PreviewFixtures.populatedSnapshot.apps ?? []
        var handles: [Int32: PreviewForceQuitHandle] = [:]
        for app in apps {
            guard let bundleIdentifier = app.bundleIdentifier,
                  let start = app.id.startTimeTicks else { continue }
            handles[app.pid] = PreviewForceQuitHandle(
                pid: app.pid,
                bundleIdentifier: bundleIdentifier,
                executableName: app.executableName,
                startTimeTicks: start
            )
        }
        return ForceQuitService(
            resolve: { pid in handles[pid] },
            currentPID: 999_999,
            currentBundleIdentifier: "local.macpulse.app"
        )
    }()

    static var forceQuitTarget: ForceQuitTarget {
        guard let app = M1PreviewFixtures.populatedSnapshot.apps?.first else {
            return ForceQuitTarget(
                instanceID: AppInstanceID(pid: 4101, startTimeTicks: 1, bundleIdentifier: "local.preview.app"),
                pid: 4101,
                name: "Preview App",
                bundleIdentifier: "local.preview.app",
                executableName: "Preview"
            )
        }
        return ForceQuitTarget(app: app)
    }

    // MARK: - Snapshots

    static var overviewSnapshot: OverviewSnapshot {
        let base = M1PreviewFixtures.populatedSnapshot
        return OverviewSnapshot(
            system: base.system,
            reference: base.reference,
            apps: base.apps,
            appsSampledAt: base.appsSampledAt,
            workloads: populatedWorkloads,
            workloadsSampledAt: base.appsSampledAt
        )
    }

    static var partialOverviewSnapshot: OverviewSnapshot {
        let base = M1PreviewFixtures.warmingUpSnapshot
        return OverviewSnapshot(
            system: base.system,
            reference: base.reference,
            apps: base.apps,
            appsSampledAt: base.appsSampledAt,
            workloads: partialWorkloads,
            workloadsSampledAt: base.appsSampledAt
        )
    }

    static var emptyWorkloads: WorkloadSnapshot {
        WorkloadSnapshot(
            capturedAt: at,
            workloads: WorkloadGroupID.allGroups.map { usage($0, members: []) }
        )
    }

    static var populatedWorkloads: WorkloadSnapshot {
        let xcodeRoot = member(
            pid: 4101, start: 1_000_000, name: "Xcode", exe: "Xcode",
            role: "Xcode", confidence: .exact, reason: "Bundle ID com.apple.dt.Xcode",
            isRoot: true, depth: 0, cpu: 135.2, footprint: 9_040_000_000
        )
        let swiftFrontend = member(
            pid: 4102, start: 1_000_010, name: "swift-frontend", exe: "swift-frontend",
            role: "Swift compiler", confidence: .inferred,
            reason: "Child process of Xcode (PID 4101)", depth: 1,
            parentID: xcodeRoot.id, cpu: 62.4, footprint: 1_450_000_000
        )
        let sourceKit = member(
            pid: 4103, start: 1_000_020, name: "sourcekit-lsp", exe: "sourcekit-lsp",
            role: "SourceKit-LSP", confidence: .inferred,
            reason: "Child process of Xcode (PID 4101)", depth: 1,
            parentID: xcodeRoot.id, cpu: 18.9, footprint: 620_000_000
        )

        let simulatorRoot = member(
            pid: 4202, start: 2_000_000, name: "Simulator", exe: "Simulator",
            role: "Simulator", confidence: .exact, reason: "Bundle ID com.apple.iphonesimulator",
            isRoot: true, depth: 0, cpu: 12.3, footprint: 4_400_000_000
        )
        let simulatorService = member(
            pid: 4203, start: 2_000_040, name: "com.apple.CoreSimulator.CoreSimulatorService",
            exe: "com.apple.CoreSimulator.CoreSimulatorService",
            role: "CoreSimulator service", confidence: .inferred,
            reason: "CoreSimulator service", depth: 0, cpu: 3.1, footprint: 310_000_000
        )
        let simulatorRuntime = member(
            pid: 4204, start: 2_000_050, name: "launchd_sim", exe: "launchd_sim",
            role: "launchd_sim (device)", confidence: .inferred,
            reason: "Simulator runtime process", depth: 1,
            parentID: simulatorRoot.id, cpu: 6.8, footprint: 1_150_000_000
        )

        let vsCodeRoot = member(
            pid: 4303, start: 3_000_000, name: "Visual Studio Code", exe: "Electron",
            role: "VS Code", confidence: .exact, reason: "Bundle ID com.microsoft.VSCode",
            isRoot: true, depth: 0, cpu: 34.7, footprint: 2_100_000_000
        )
        let renderer = member(
            pid: 4304, start: 3_000_030, name: "Code Helper (Renderer)", exe: "Code Helper (Renderer)",
            role: "VS Code renderer", confidence: .inferred,
            reason: "Child process of VS Code (PID 4303)", depth: 1,
            parentID: vsCodeRoot.id, cpu: 9.5, footprint: 720_000_000
        )
        let extensionHost = member(
            pid: 4305, start: 3_000_035, name: "Code Helper (Plugin)", exe: "Code Helper (Plugin)",
            role: "VS Code extension host", confidence: .inferred,
            reason: "Child process of VS Code (PID 4303)", depth: 1,
            parentID: vsCodeRoot.id, cpu: 14.2, footprint: 840_000_000
        )
        let extensionNode = member(
            pid: 4306, start: 3_000_060, name: "node", exe: "node",
            role: "Node (child of VS Code)", confidence: .inferred,
            reason: "Child process of VS Code extension host (PID 4305)", depth: 2,
            parentID: extensionHost.id, cpu: 5.1, footprint: 240_000_000
        )

        let codexRoot = member(
            pid: 4404, start: 4_000_000, name: "codex", exe: "codex",
            role: "Codex CLI", confidence: .exact, reason: "Executable codex",
            isRoot: true, depth: 0, cpu: 28.4, footprint: 410_000_000
        )
        let codexNode = member(
            pid: 4405, start: 4_000_020, name: "node", exe: "node",
            role: "Node (child of Codex CLI)", confidence: .inferred,
            reason: "Child process of Codex CLI (PID 4404)", depth: 1,
            parentID: codexRoot.id, cpu: 21.7, footprint: 360_000_000
        )

        let sharedLSP = member(
            pid: 4506, start: 5_000_000, name: "sourcekit-lsp", exe: "sourcekit-lsp",
            role: "SourceKit-LSP", confidence: .shared,
            reason: "Independent toolchain daemon, shared", depth: 0,
            cpu: 4.3, footprint: 290_000_000
        )
        let sharedMCP = WorkloadProcess(
            id: ProcessIdentity(pid: 4507, startTimeMicros: 5_000_100),
            pid: 4507, name: "mcp-server-github", executableName: "mcp-server-github",
            role: "MCP server · mcp-server-github", confidence: .shared,
            reason: "Shared MCP server, client unknown", isRoot: false,
            parentID: nil, depth: 0,
            cpu: .unavailable(.warmingUp, unit: OverviewEngine.cpuUnit, source: "fixture"),
            footprint: availableFootprint(180_000_000)
        )

        let unattributedPython = WorkloadProcess(
            id: ProcessIdentity(pid: 4608, startTimeMicros: 6_000_000),
            pid: 4608, name: "python3", executableName: "python3",
            role: "Runtime · python3", confidence: .unknown,
            reason: "Generic runtime without ownership evidence", isRoot: false,
            parentID: nil, depth: 0,
            cpu: availableCPU(7.6),
            footprint: availableFootprint(150_000_000)
        )

        return WorkloadSnapshot(
            capturedAt: at,
            workloads: [
                usage(.tool(.xcode), members: [xcodeRoot, swiftFrontend, sourceKit]),
                usage(.tool(.simulator), members: [simulatorRoot, simulatorRuntime, simulatorService]),
                usage(.tool(.vsCode), members: [vsCodeRoot, renderer, extensionHost, extensionNode]),
                usage(.tool(.codex), members: [codexRoot, codexNode]),
                usage(.shared, members: [sharedLSP, sharedMCP]),
                usage(.unattributed, members: [unattributedPython]),
            ]
        )
    }

    /// Fixture có thành viên đang làm nóng, thiếu quyền và nhóm trống để
    /// kiểm tra coverage/trạng thái unavailable trong preview.
    static var partialWorkloads: WorkloadSnapshot {
        let xcodeRoot = member(
            pid: 5101, start: 1_000_000, name: "Xcode", exe: "Xcode",
            role: "Xcode", confidence: .exact, reason: "Bundle ID com.apple.dt.Xcode",
            isRoot: true, depth: 0, cpu: 48.0, footprint: 8_120_000_000
        )
        let warmingChild = WorkloadProcess(
            id: ProcessIdentity(pid: 5102, startTimeMicros: 1_000_030),
            pid: 5102, name: "swift-frontend", executableName: "swift-frontend",
            role: "Swift compiler", confidence: .inferred,
            reason: "Child process of Xcode (PID 5101)", isRoot: false,
            parentID: xcodeRoot.id, depth: 1,
            cpu: .unavailable(.warmingUp, unit: OverviewEngine.cpuUnit, source: "fixture"),
            footprint: availableFootprint(900_000_000)
        )
        let deniedChild = WorkloadProcess(
            id: ProcessIdentity(pid: 5103, startTimeMicros: 1_000_040),
            pid: 5103, name: "clang", executableName: "clang",
            role: "Clang", confidence: .inferred,
            reason: "Child process of Xcode (PID 5101)", isRoot: false,
            parentID: xcodeRoot.id, depth: 1,
            cpu: .unavailable(.permissionDenied, unit: OverviewEngine.cpuUnit, source: "fixture"),
            footprint: .unavailable(.permissionDenied, unit: "bytes", source: "fixture")
        )
        let staleCodex = WorkloadProcess(
            id: ProcessIdentity(pid: 5404, startTimeMicros: 4_000_000),
            pid: 5404, name: "codex", executableName: "codex",
            role: "Codex CLI", confidence: .exact, reason: "Executable codex",
            isRoot: true, parentID: nil, depth: 0,
            cpu: .stale(2.0, unit: OverviewEngine.cpuUnit, source: "fixture", lastSuccessfulAt: at.addingTimeInterval(-10), reason: .sampleExpired),
            footprint: .stale(410_000_000, unit: "bytes", source: "fixture", lastSuccessfulAt: at.addingTimeInterval(-10), reason: .sampleExpired)
        )
        return WorkloadSnapshot(
            capturedAt: at,
            workloads: [
                usage(.tool(.xcode), members: [xcodeRoot, warmingChild, deniedChild]),
                usage(.tool(.simulator), members: []),
                usage(.tool(.vsCode), members: []),
                usage(.tool(.codex), members: [staleCodex]),
                usage(.shared, members: []),
                usage(.unattributed, members: []),
            ]
        )
    }

    // MARK: - Helpers

    private static func availableCPU(_ value: Double, at date: Date = at) -> MetricReading<Double> {
        .available(value, unit: OverviewEngine.cpuUnit, source: "fixture", capturedAt: date)
    }

    private static func availableFootprint(_ bytes: UInt64, at date: Date = at) -> MetricReading<UInt64> {
        .available(bytes, unit: "bytes", source: "fixture", capturedAt: date)
    }

    private static func member(
        pid: Int32,
        start: UInt64,
        name: String,
        exe: String?,
        role: String,
        confidence: AttributionConfidence,
        reason: String,
        isRoot: Bool = false,
        depth: Int,
        parentID: ProcessIdentity? = nil,
        cpu: Double,
        footprint: UInt64
    ) -> WorkloadProcess {
        WorkloadProcess(
            id: ProcessIdentity(pid: pid, startTimeMicros: start),
            pid: pid,
            name: name,
            executableName: exe,
            role: role,
            confidence: confidence,
            reason: reason,
            isRoot: isRoot,
            parentID: parentID,
            depth: depth,
            cpu: availableCPU(cpu),
            footprint: availableFootprint(footprint)
        )
    }

    private static func usage(_ id: WorkloadGroupID, members: [WorkloadProcess]) -> WorkloadUsage {
        let total = members.count
        let freshCPU = members.compactMap { $0.cpu.hasFreshValue ? $0.cpu.value : nil }
        let freshFootprint = members.compactMap { $0.footprint.hasFreshValue ? $0.footprint.value : nil }
        let coverage = WorkloadCoverage(
            measuredCPU: freshCPU.count,
            measuredFootprint: freshFootprint.count,
            total: total
        )

        let cpu: MetricReading<Double>
        if total == 0 {
            cpu = .unavailable(.notCollected, unit: OverviewEngine.cpuUnit, source: "fixture")
        } else if freshCPU.isEmpty {
            let reason = members.compactMap { $0.cpu.unavailableReason }.first ?? .readFailed
            cpu = .unavailable(reason, unit: OverviewEngine.cpuUnit, source: "fixture")
        } else if freshCPU.count == total {
            cpu = .available(freshCPU.reduce(0, +), unit: OverviewEngine.cpuUnit, source: "Fixture total", capturedAt: at)
        } else {
            cpu = .estimated(freshCPU.reduce(0, +), unit: OverviewEngine.cpuUnit, source: "Fixture total", capturedAt: at)
        }

        let footprint: MetricReading<UInt64>
        if total == 0 {
            footprint = .unavailable(.notCollected, unit: "bytes", source: "fixture")
        } else if freshFootprint.isEmpty {
            let reason = members.compactMap { $0.footprint.unavailableReason }.first ?? .readFailed
            footprint = .unavailable(reason, unit: "bytes", source: "fixture")
        } else {
            footprint = .estimated(freshFootprint.reduce(0, +), unit: "bytes", source: "Fixture estimated total", capturedAt: at)
        }

        return WorkloadUsage(
            id: id,
            title: id.title,
            members: members,
            cpu: cpu,
            footprint: footprint,
            coverage: coverage,
            capturedAt: total == 0 ? nil : at
        )
    }
}

/// Handle giả cho preview: chỉ đổi cờ trong bộ nhớ, không gọi hệ thống.
@MainActor
private final class PreviewForceQuitHandle: ForceQuitApplicationHandle {
    let pid: Int32
    let bundleIdentifier: String?
    let executableName: String?
    let startTimeTicks: UInt64?
    let isRegularActivationPolicy = true
    let isSameUser = true
    let isSystemProcess = false
    let isSystemApplication = false
    private var alive = true

    init(pid: Int32, bundleIdentifier: String?, executableName: String?, startTimeTicks: UInt64?) {
        self.pid = pid
        self.bundleIdentifier = bundleIdentifier
        self.executableName = executableName
        self.startTimeTicks = startTimeTicks
    }

    var isTerminated: Bool { !alive }

    var isOriginalInstanceAlive: Bool { alive }

    func requestForceTerminate() -> Bool {
        alive = false
        return true
    }
}
#endif
