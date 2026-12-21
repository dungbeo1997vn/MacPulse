import Darwin
import Foundation

/// Kết quả phân loại một tiến trình. Chỉ chứa nhãn đã phân loại, không chứa
/// đường dẫn đầy đủ, argv hay environment.
struct ProcessAttribution: Sendable, Equatable {
    let group: WorkloadGroupID
    let confidence: AttributionConfidence
    let role: String
    let reason: String
    let isRoot: Bool
    let parentID: ProcessIdentity?

    func withParentID(_ parentID: ProcessIdentity?) -> ProcessAttribution {
        ProcessAttribution(
            group: group, confidence: confidence, role: role, reason: reason,
            isRoot: isRoot, parentID: parentID
        )
    }
}

/// Luật phân nhóm thuần (không I/O), test được bằng fixture tiến trình.
///
/// Thứ tự ưu tiên:
/// 1. Root trực tiếp: bundle ID hoặc executable chuyên biệt (exact).
/// 2. Ancestry hợp lệ: tổ tiên gần nhất đã thuộc một tool family (inferred).
/// 3. Dấu hiệu độc lập: daemon toolchain, LSP/MCP dùng chung (shared),
///    hoặc runtime dev chung thiếu chủ sở hữu (unknown/unattributed).
/// 4. Còn lại không đưa vào snapshot workload.
///
/// Mỗi tiến trình chỉ có một primary group; không cộng chéo giữa các nhóm.
enum WorkloadAttributor {
    private struct Context {
        let xcodeBundlePaths: [String]
        let simulatorBundlePaths: [String]
        let vsCodeBundlePaths: [String]
    }

    static func attribute(
        observations: [ProcessObservation],
        currentUserID: uid_t
    ) -> [ProcessIdentity: ProcessAttribution] {
        var byPID: [Int32: ProcessObservation] = [:]
        var byIdentity: [ProcessIdentity: ProcessObservation] = [:]
        var eligible: [ProcessObservation] = []

        for observation in observations where observation.pid > 0 && !observation.isZombie {
            guard byPID[observation.pid] == nil else { continue }
            byPID[observation.pid] = observation
            byIdentity[observation.identity] = observation
            if observation.uid == currentUserID {
                eligible.append(observation)
            }
        }
        guard !eligible.isEmpty else { return [:] }

        let context = makeContext(from: observations)
        var result: [ProcessIdentity: ProcessAttribution] = [:]
        var attempted = Set<ProcessIdentity>()

        func resolve(_ observation: ProcessObservation) -> ProcessAttribution? {
            let identity = observation.identity
            if let existing = result[identity] { return existing }
            if attempted.contains(identity) { return nil }
            attempted.insert(identity)

            guard observation.uid == currentUserID, !observation.isZombie else { return nil }

            if let root = directRoot(for: observation, context: context) {
                result[identity] = root
                return root
            }

            if let parent = validParent(of: observation, byPID: byPID),
               let parentObservation = byPID[parent.pid] {
                if let parentAttribution = resolve(parentObservation),
                   case .tool(let family) = parentAttribution.group {
                    let attribution = ProcessAttribution(
                        group: .tool(family),
                        confidence: .inferred,
                        role: roleLabel(for: observation, family: family),
                        reason: "Child process of \(parentAttribution.role) (PID \(parentObservation.pid))",
                        isRoot: false,
                        parentID: parentObservation.identity
                    )
                    result[identity] = attribution
                    return attribution
                }
            }

            if let standalone = standaloneAttribution(
                for: observation, context: context, byPID: byPID
            ) {
                result[identity] = standalone
                return standalone
            }
            return nil
        }

        for observation in eligible {
            _ = resolve(observation)
        }

        // Chỉ giữ parentID khi parent là thành viên cùng nhóm trong snapshot này.
        // Parent mất metadata hoặc khác nhóm thì child đứng riêng ở gốc cây.
        for (identity, attribution) in result {
            guard let observation = byIdentity[identity] else { continue }
            var parentID: ProcessIdentity?
            if let parent = validParent(of: observation, byPID: byPID),
               let parentAttribution = result[parent.identity],
               parentAttribution.group == attribution.group {
                parentID = parent.identity
            }
            if parentID != attribution.parentID {
                result[identity] = attribution.withParentID(parentID)
            }
        }

        return result
    }

    // MARK: - Context và cây

    private static func makeContext(from observations: [ProcessObservation]) -> Context {
        Context(
            xcodeBundlePaths: bundlePaths(in: observations, bundleIdentifier: "com.apple.dt.Xcode"),
            simulatorBundlePaths: bundlePaths(in: observations, bundleIdentifier: "com.apple.iphonesimulator"),
            vsCodeBundlePaths: bundlePaths(in: observations, bundleIdentifier: "com.microsoft.VSCode")
        )
    }

    private static func bundlePaths(
        in observations: [ProcessObservation],
        bundleIdentifier: String
    ) -> [String] {
        var seen = Set<String>()
        var paths: [String] = []
        for observation in observations where observation.bundleIdentifier == bundleIdentifier {
            guard let raw = observation.bundlePath, raw.count > 1 else { continue }
            let path = raw.hasSuffix("/") ? String(raw.dropLast()) : raw
            if seen.insert(path).inserted { paths.append(path) }
        }
        return paths
    }

    /// Một parent chỉ hợp lệ khi còn trong snapshot, không zombie, khác identity
    /// và bắt đầu trước hoặc cùng lúc với child. PID bị tái sử dụng bởi tiến trình
    /// mới hơn sẽ làm liên kết bị bỏ thay vì gán child nhầm root.
    static func validParent(
        of child: ProcessObservation,
        byPID: [Int32: ProcessObservation]
    ) -> ProcessObservation? {
        guard child.ppid > 0, child.ppid != child.pid,
              let parent = byPID[child.ppid],
              !parent.isZombie,
              parent.identity != child.identity,
              parent.startTimeMicros <= child.startTimeMicros else {
            return nil
        }
        return parent
    }

    // MARK: - Root trực tiếp

    private static func directRoot(
        for observation: ProcessObservation,
        context: Context
    ) -> ProcessAttribution? {
        if let bundleIdentifier = observation.bundleIdentifier {
            switch bundleIdentifier {
            case "com.apple.dt.Xcode":
                return root(.xcode, role: "Xcode", reason: "Bundle ID com.apple.dt.Xcode")
            case "com.apple.iphonesimulator":
                return root(.simulator, role: "Simulator", reason: "Bundle ID com.apple.iphonesimulator")
            case "com.microsoft.VSCode":
                return root(.vsCode, role: "VS Code", reason: "Bundle ID com.microsoft.VSCode")
            default:
                break
            }
        }

        let exe = normalizedExecutable(observation)
        let path = observation.executablePath ?? ""

        if exe == "codex", !isInsideForeignAppBundle(path: path, allowedAppPrefixes: ["codex"]) {
            return root(.codex, role: "Codex CLI", reason: "Executable codex")
        }
        if exe == "xcodebuild" {
            return root(.xcode, role: "xcodebuild", reason: "Executable xcodebuild")
        }
        if exe == "code", path.contains("/Contents/Resources/app/bin/") {
            return root(.vsCode, role: "VS Code CLI", reason: "Executable code trong VS Code")
        }
        if exe == "simctl" {
            return root(.simulator, role: "simctl", reason: "Executable simctl")
        }
        return nil
    }

    private static func root(
        _ family: WorkloadFamily,
        role: String,
        reason: String
    ) -> ProcessAttribution {
        ProcessAttribution(
            group: .tool(family), confidence: .exact, role: role,
            reason: reason, isRoot: true, parentID: nil
        )
    }

    // MARK: - Phân loại độc lập (không có ancestor sở hữu)

    private static func standaloneAttribution(
        for observation: ProcessObservation,
        context: Context,
        byPID: [Int32: ProcessObservation]
    ) -> ProcessAttribution? {
        let rawExe = normalizedExecutable(observation)
        let path = observation.executablePath ?? ""

        // Helper VS Code bị reparent khỏi app chính nhưng vẫn nằm trong bundle.
        if isInside(path, bundlePaths: context.vsCodeBundlePaths)
            || path.contains("/Visual Studio Code.app/Contents/") {
            return ProcessAttribution(
                group: .tool(.vsCode), confidence: .inferred,
                role: vsCodeRole(for: observation, isRoot: false),
                reason: "Inside VS Code bundle", isRoot: false, parentID: nil
            )
        }

        // Simulator: CoreSimulator service, trampoline, runtime thiết bị.
        if isSimulatorProcess(observation, path: path, exe: rawExe, context: context) {
            return ProcessAttribution(
                group: .tool(.simulator), confidence: .inferred,
                role: simulatorRole(observation, path: path, exe: rawExe),
                reason: simulatorReason(observation, path: path, exe: rawExe, context: context),
                isRoot: false, parentID: nil
            )
        }

        // Toolchain Xcode hoặc toolchain độc lập không rõ agent gọi.
        if isXcodeProcess(observation, path: path, exe: rawExe, context: context) {
            let isDaemon = xcodeDaemonNames.contains(rawExe)
            let reason: String
            if isDaemon {
                reason = "Independent toolchain daemon, shared"
            } else if isXcodeBundlePath(path, context: context) {
                reason = "Xcode toolchain process, agent unknown"
            } else {
                reason = "Toolchain process, agent unknown"
            }
            return ProcessAttribution(
                group: .shared, confidence: .shared,
                role: xcodeRole(for: observation, exe: rawExe),
                reason: reason, isRoot: false, parentID: nil
            )
        }

        if languageServerNames.contains(rawExe) {
            return ProcessAttribution(
                group: .shared, confidence: .shared,
                role: "Language server · \(displayExecutable(observation))",
                reason: "Independent language server, may serve multiple editors",
                isRoot: false, parentID: nil
            )
        }

        if isMCPServer(rawExe) {
            return ProcessAttribution(
                group: .shared, confidence: .shared,
                role: "MCP server · \(displayExecutable(observation))",
                reason: "Shared MCP server, client unknown",
                isRoot: false, parentID: nil
            )
        }

        // Runtime chung chỉ vào Unattributed khi không thuộc app GUI nào khác.
        // Helper của app thường do adapter app xử lý, không đổ vào Unattributed;
        // shell đứng giữa (Terminal → zsh → node) là ngữ cảnh dev, không phải chủ sở hữu.
        let runtimePath = observation.executablePath ?? ""
        if isGenericRuntime(rawExe),
           !isOwnedByGUIApp(observation, byPID: byPID),
           outermostAppBundleName(in: runtimePath) == nil {
            return ProcessAttribution(
                group: .unattributed, confidence: .unknown,
                role: "Runtime · \(displayExecutable(observation))",
                reason: "Generic runtime without ownership evidence",
                isRoot: false, parentID: nil
            )
        }

        return nil
    }

    private static let shellNames: Set<String> = [
        "zsh", "bash", "sh", "fish", "tcsh", "ksh", "dash", "login", "env",
    ]

    /// True nếu tiến trình runtime nằm trong bundle app khác, hoặc có tổ tiên
    /// gần là app GUI/helper trong bundle trước khi gặp một shell.
    private static func isOwnedByGUIApp(
        _ observation: ProcessObservation,
        byPID: [Int32: ProcessObservation]
    ) -> Bool {
        if let path = observation.executablePath,
           outermostAppBundleName(in: path) != nil {
            return true
        }
        var current = observation
        var visited = Set<ProcessIdentity>()
        for _ in 0..<128 {
            guard visited.insert(current.identity).inserted,
                  let parent = validParent(of: current, byPID: byPID) else { return false }
            if parent.bundleIdentifier != nil || parent.bundlePath != nil { return true }
            if shellNames.contains(normalizedExecutable(parent)) { return false }
            if let path = parent.executablePath,
               outermostAppBundleName(in: path) != nil {
                return true
            }
            current = parent
        }
        return false
    }

    // MARK: - Simulator

    private static let simulatorExecutableNames: Set<String> = [
        "com.apple.coresimulator.coresimulatorservice",
        "coresimulatorservice",
        "simulatortrampoline",
        "simdiskimaged",
        "simlaunchhost.arm64",
        "simlaunchhost",
        "simstreamprocessorservice",
        "simrendererserver",
        "simmetalhost",
        "simaudioprocessorservice",
        "coresimulatorbridge",
        "launchd_sim",
    ]

    private static func isSimulatorProcess(
        _ observation: ProcessObservation,
        path: String,
        exe: String,
        context: Context
    ) -> Bool {
        if isInside(path, bundlePaths: context.simulatorBundlePaths)
            || path.contains("/Simulator.app/Contents/") {
            return true
        }
        if path.contains("/CoreSimulator.framework/")
            || path.contains("/CoreSimulator/")
            || path.contains(".simruntime/")
            || path.contains("SimulatorRuntime") {
            return true
        }
        return simulatorExecutableNames.contains(exe)
    }

    private static func simulatorReason(
        _ observation: ProcessObservation,
        path: String,
        exe: String,
        context: Context
    ) -> String {
        if path.contains("/CoreSimulator.framework/")
            || exe == "com.apple.coresimulator.coresimulatorservice"
            || exe == "coresimulatorservice"
            || exe == "simulatortrampoline"
            || exe == "simdiskimaged"
            || exe == "simlaunchhost.arm64"
            || exe == "simlaunchhost" {
            return "CoreSimulator service"
        }
        if path.contains(".simruntime/") || path.contains("SimulatorRuntime")
            || path.contains("/CoreSimulator/Devices/") {
            return "Simulator runtime process"
        }
        if isInside(path, bundlePaths: context.simulatorBundlePaths)
            || path.contains("/Simulator.app/Contents/") {
            return "Inside Simulator.app bundle"
        }
        return "CoreSimulator process"
    }

    private static func simulatorRole(
        _ observation: ProcessObservation,
        path: String,
        exe: String
    ) -> String {
        switch exe {
        case "com.apple.coresimulator.coresimulatorservice", "coresimulatorservice":
            return "CoreSimulator service"
        case "simulatortrampoline":
            return "Simulator trampoline"
        case "simdiskimaged":
            return "simdiskimaged"
        case "simlaunchhost", "simlaunchhost.arm64":
            return "SimLaunchHost"
        case "launchd_sim":
            return "launchd_sim (device)"
        case "simstreamprocessorservice", "simrendererserver", "simmetalhost",
             "simaudioprocessorservice", "coresimulatorbridge":
            return sanitized(displayExecutable(observation), maxLength: 40)
        default:
            break
        }
        if path.contains(".simruntime/") || path.contains("SimulatorRuntime") {
            return "Simulator runtime process"
        }
        return "Simulator helper"
    }

    // MARK: - Xcode toolchain

    private static let xcodeToolNames: Set<String> = [
        "swift-frontend",
        "swiftc",
        "swift",
        "swift-driver",
        "swift-build",
        "clang",
        "clang++",
        "ld",
        "ld-prime",
        "lld",
        "actool",
        "ibtool",
        "momc",
        "metal",
        "metallib",
        "metalpath",
        "codesign",
        "dsymutil",
        "lipo",
        "strip",
        "xcodebuild",
        "swift-plugin-server",
        "sourcekitservice",
        "sourcekit-lsp",
        "sourcekitd",
        "lldb",
        "debugserver",
        "com.apple.dt.skagent",
        "com.apple.dt.externalviewservice",
        "swbbuildservice",
        "swbbuildservicebundle",
        "dtservicehub",
    ]

    private static let xcodeDaemonNames: Set<String> = [
        "sourcekitservice",
        "sourcekit-lsp",
        "sourcekitd",
        "com.apple.dt.skagent",
        "com.apple.dt.externalviewservice",
        "swbbuildservice",
        "swbbuildservicebundle",
        "dtservicehub",
        "swift-plugin-server",
    ]

    private static func isXcodeProcess(
        _ observation: ProcessObservation,
        path: String,
        exe: String,
        context: Context
    ) -> Bool {
        if isXcodeBundlePath(path, context: context) { return true }
        if path.contains("/Contents/Developer/")
            || path.contains("/XcodeDefault.xctoolchain/")
            || path.contains("/Contents/SharedFrameworks/SourceKit")
            || path.contains("/Contents/SharedFrameworks/SwiftBuild") {
            return true
        }
        return xcodeToolNames.contains(exe)
    }

    private static func isXcodeBundlePath(_ path: String, context: Context) -> Bool {
        if isInside(path, bundlePaths: context.xcodeBundlePaths) { return true }
        guard let appName = outermostAppBundleName(in: path)?.lowercased() else { return false }
        return appName.hasPrefix("xcode")
    }

    private static func xcodeRole(for observation: ProcessObservation, exe: String) -> String {
        switch exe {
        case "swift-frontend":
            return "Swift compiler"
        case "swiftc", "swift-driver", "swift-build":
            return "Swift toolchain"
        case "swift":
            return "Swift driver"
        case "clang", "clang++":
            return "Clang"
        case "ld", "ld-prime", "lld":
            return "Linker"
        case "lldb":
            return "LLDB"
        case "sourcekit-lsp":
            return "SourceKit-LSP"
        case "sourcekitservice", "sourcekitd", "com.apple.dt.skagent":
            return "SourceKit"
        case "swbbuildservice", "swbbuildservicebundle":
            return "Xcode build service"
        case "dtservicehub":
            return "Xcode service hub"
        case "swift-plugin-server":
            return "Swift plugin server"
        case "com.apple.dt.externalviewservice":
            return "Xcode external view service"
        case "xcodebuild":
            return "xcodebuild"
        case "codesign":
            return "Code signing"
        case "actool", "ibtool", "momc", "metal", "metallib", "metalpath":
            return "Xcode build tool"
        default:
            return displayExecutable(observation)
        }
    }

    // MARK: - LSP, MCP, runtime chung

    private static let languageServerNames: Set<String> = [
        "clangd",
        "typescript-language-server",
        "tsserver",
        "pyright-langserver",
        "pylsp",
        "rust-analyzer",
        "gopls",
        "jdtls",
        "kotlin-language-server",
        "lua-language-server",
        "bash-language-server",
        "yaml-language-server",
        "vscode-json-languageserver",
        "eslint",
        "eslint_d",
        "prettier",
        "biome",
    ]

    private static let genericRuntimeNames: Set<String> = [
        "node",
        "nodejs",
        "java",
        "python",
        "python3",
        "ruby",
        "bun",
        "deno",
        "npm",
        "npx",
        "pnpm",
        "yarn",
        "corepack",
        "electron",
        "dotnet",
    ]

    private static func isGenericRuntime(_ exe: String) -> Bool {
        genericRuntimeNames.contains(exe)
            || exe.hasPrefix("python3.")
            || exe.hasPrefix("python2.")
    }

    private static func isMCPServer(_ exe: String) -> Bool {
        exe.contains("mcp-server")
            || exe.contains("mcp_server")
            || exe.hasPrefix("mcp-")
            || exe.hasSuffix("-mcp")
            || exe.hasSuffix("_mcp")
    }

    // MARK: - Nhãn vai trò

    private static func roleLabel(
        for observation: ProcessObservation,
        family: WorkloadFamily
    ) -> String {
        let exe = normalizedExecutable(observation)
        switch family {
        case .xcode:
            return xcodeRole(for: observation, exe: exe)
        case .simulator:
            return simulatorRole(
                observation,
                path: observation.executablePath ?? "",
                exe: exe
            )
        case .vsCode:
            return vsCodeRole(for: observation, isRoot: false)
        case .codex:
            if xcodeToolNames.contains(exe) || languageServerNames.contains(exe) {
                return xcodeRole(for: observation, exe: exe)
            }
            if exe == "node" {
                return "Node (child of Codex CLI)"
            }
            return displayExecutable(observation)
        }
    }

    private static func vsCodeRole(
        for observation: ProcessObservation,
        isRoot: Bool
    ) -> String {
        if isRoot { return "VS Code" }
        let exe = normalizedExecutable(observation)
        let combined = "\(observation.name) \(observation.executableName ?? "")".lowercased()

        if exe == "code" { return "VS Code CLI" }
        if combined.contains("crashpad") { return "VS Code crash handler" }
        if combined.contains("renderer") { return "VS Code renderer" }
        if combined.contains("extension host")
            || combined.contains("exthost")
            || combined.contains("plugin") {
            return "VS Code extension host"
        }
        if combined.contains("gpu") { return "VS Code GPU process" }
        if combined.contains("pty") { return "VS Code terminal host" }
        if combined.contains("utility") { return "VS Code utility process" }
        if combined.contains("code helper") { return "VS Code helper" }
        if exe == "node" { return "Node (child of VS Code)" }
        return displayExecutable(observation)
    }

    // MARK: - Tiện ích chuỗi và đường dẫn

    private static func normalizedExecutable(_ observation: ProcessObservation) -> String {
        let raw = observation.executableName ?? observation.name
        return raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func displayExecutable(_ observation: ProcessObservation) -> String {
        sanitized(observation.executableName ?? observation.name, maxLength: 40)
    }

    /// Chuẩn hóa nhãn hiển thị: một dòng, bỏ control character, giới hạn độ dài.
    static func sanitized(_ text: String, maxLength: Int) -> String {
        let singleLine = text
            .split(whereSeparator: { $0.isWhitespace || $0.isNewline })
            .joined(separator: " ")
        let scalars = singleLine.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0)
        }
        let result = String(String.UnicodeScalarView(scalars.prefix(maxLength)))
        return result.isEmpty ? "Process" : result
    }

    private static func isInside(_ path: String, bundlePaths: [String]) -> Bool {
        guard !path.isEmpty else { return false }
        return bundlePaths.contains { bundle in
            path == bundle || path.hasPrefix(bundle + "/")
        }
    }

    private static func outermostAppBundleName(in path: String) -> String? {
        guard !path.isEmpty else { return nil }
        for component in path.split(separator: "/") where component.lowercased().hasSuffix(".app") {
            return String(component)
        }
        return nil
    }

    private static func isInsideForeignAppBundle(
        path: String,
        allowedAppPrefixes: [String]
    ) -> Bool {
        guard let appName = outermostAppBundleName(in: path)?.lowercased() else {
            return false
        }
        let base = appName.hasSuffix(".app") ? String(appName.dropLast(4)) : appName
        return !allowedAppPrefixes.contains { base.hasPrefix($0) }
    }
}
