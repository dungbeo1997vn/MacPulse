import Darwin
import Testing
@testable import MacPulse

@Suite("WorkloadAttributor")
struct WorkloadAttributorTests {
    private let userID = getuid()
    private let otherUserID = getuid() &+ 1

    private func observation(
        pid: Int32,
        ppid: Int32 = 1,
        start: UInt64,
        name: String,
        exePath: String? = nil,
        exe: String? = nil,
        bundleID: String? = nil,
        bundlePath: String? = nil,
        uid: uid_t? = nil,
        zombie: Bool = false,
        flags: UInt32 = 0
    ) -> ProcessObservation {
        ProcessObservation(
            pid: pid,
            ppid: ppid,
            startTimeMicros: start,
            name: name,
            executablePath: exePath,
            executableName: exe,
            bundleIdentifier: bundleID,
            bundlePath: bundlePath,
            uid: uid ?? userID,
            isZombie: zombie,
            flags: flags
        )
    }

    private func identity(pid: Int32, start: UInt64) -> ProcessIdentity {
        ProcessIdentity(pid: pid, startTimeMicros: start)
    }

    @Test("Bốn adapter P0: root exact và con kế thừa family qua ancestry")
    func fourAdaptersAndDescendants() {
        let xcodeRoot = observation(
            pid: 100, start: 100, name: "Xcode", exePath: "/Applications/Xcode.app/Contents/MacOS/Xcode",
            exe: "Xcode", bundleID: "com.apple.dt.Xcode", bundlePath: "/Applications/Xcode.app/"
        )
        let compiler = observation(
            pid: 101, ppid: 100, start: 200, name: "swift-frontend",
            exePath: "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-frontend",
            exe: "swift-frontend"
        )
        let sourceKitChild = observation(
            pid: 102, ppid: 100, start: 250, name: "sourcekit-lsp",
            exePath: "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/sourcekit-lsp",
            exe: "sourcekit-lsp"
        )

        let simulatorRoot = observation(
            pid: 200, start: 300, name: "Simulator",
            exePath: "/Applications/Xcode.app/Contents/Developer/Applications/Simulator.app/Contents/MacOS/Simulator",
            exe: "Simulator", bundleID: "com.apple.iphonesimulator",
            bundlePath: "/Applications/Xcode.app/Contents/Developer/Applications/Simulator.app"
        )
        let simulatorRuntime = observation(
            pid: 201, ppid: 200, start: 400, name: "launchd_sim",
            exePath: "/Library/Developer/CoreSimulator/Volumes/iOS/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS.simruntime/Contents/Resources/RuntimeRoot/usr/libexec/launchd_sim",
            exe: "launchd_sim"
        )

        let vsCodeRoot = observation(
            pid: 300, start: 500, name: "Visual Studio Code",
            exePath: "/Applications/Visual Studio Code.app/Contents/MacOS/Electron",
            exe: "Electron", bundleID: "com.microsoft.VSCode",
            bundlePath: "/Applications/Visual Studio Code.app"
        )
        let renderer = observation(
            pid: 301, ppid: 300, start: 600, name: "Code Helper (Renderer)",
            exePath: "/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper (Renderer).app/Contents/MacOS/Code Helper (Renderer)",
            exe: "Code Helper (Renderer)"
        )
        let extensionHost = observation(
            pid: 302, ppid: 300, start: 650, name: "Code Helper (Plugin)",
            exePath: "/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper (Plugin).app/Contents/MacOS/Code Helper (Plugin)",
            exe: "Code Helper (Plugin)"
        )
        let nodeChild = observation(
            pid: 303, ppid: 302, start: 700, name: "node",
            exePath: "/opt/homebrew/bin/node", exe: "node"
        )

        let codexRoot = observation(
            pid: 400, start: 800, name: "codex",
            exePath: "/opt/homebrew/bin/codex", exe: "codex"
        )
        let codexChild = observation(
            pid: 401, ppid: 400, start: 900, name: "node",
            exePath: "/opt/homebrew/bin/node", exe: "node"
        )

        let observations = [
            xcodeRoot, compiler, sourceKitChild,
            simulatorRoot, simulatorRuntime,
            vsCodeRoot, renderer, extensionHost, nodeChild,
            codexRoot, codexChild,
        ]
        let result = WorkloadAttributor.attribute(observations: observations, currentUserID: userID)

        #expect(result.count == observations.count)

        let xcode = result[xcodeRoot.identity]
        #expect(xcode?.group == .tool(.xcode))
        #expect(xcode?.confidence == .exact)
        #expect(xcode?.isRoot == true)
        #expect(xcode?.parentID == nil)

        let swift = result[compiler.identity]
        #expect(swift?.group == .tool(.xcode))
        #expect(swift?.confidence == .inferred)
        #expect(swift?.role == "Swift compiler")
        #expect(swift?.isRoot == false)
        #expect(swift?.parentID == xcodeRoot.identity)

        let sourceKit = result[sourceKitChild.identity]
        #expect(sourceKit?.group == .tool(.xcode))
        #expect(sourceKit?.confidence == .inferred)
        #expect(sourceKit?.role == "SourceKit-LSP")
        #expect(sourceKit?.parentID == xcodeRoot.identity)

        let simulator = result[simulatorRoot.identity]
        #expect(simulator?.group == .tool(.simulator))
        #expect(simulator?.confidence == .exact)
        #expect(simulator?.isRoot == true)

        let runtime = result[simulatorRuntime.identity]
        #expect(runtime?.group == .tool(.simulator))
        #expect(runtime?.confidence == .inferred)
        #expect(runtime?.role == "launchd_sim (device)")
        #expect(runtime?.parentID == simulatorRoot.identity)

        let vsCode = result[vsCodeRoot.identity]
        #expect(vsCode?.group == .tool(.vsCode))
        #expect(vsCode?.confidence == .exact)
        #expect(vsCode?.isRoot == true)

        let vsRenderer = result[renderer.identity]
        #expect(vsRenderer?.group == .tool(.vsCode))
        #expect(vsRenderer?.confidence == .inferred)
        #expect(vsRenderer?.role == "VS Code renderer")
        #expect(vsRenderer?.parentID == vsCodeRoot.identity)

        let host = result[extensionHost.identity]
        #expect(host?.group == .tool(.vsCode))
        #expect(host?.role == "VS Code extension host")
        #expect(host?.parentID == vsCodeRoot.identity)

        let vsNode = result[nodeChild.identity]
        #expect(vsNode?.group == .tool(.vsCode))
        #expect(vsNode?.role == "Node (child of VS Code)")
        #expect(vsNode?.parentID == extensionHost.identity)

        let codex = result[codexRoot.identity]
        #expect(codex?.group == .tool(.codex))
        #expect(codex?.confidence == .exact)
        #expect(codex?.role == "Codex CLI")
        #expect(codex?.isRoot == true)

        let codexNode = result[codexChild.identity]
        #expect(codexNode?.group == .tool(.codex))
        #expect(codexNode?.confidence == .inferred)
        #expect(codexNode?.role == "Node (child of Codex CLI)")
        #expect(codexNode?.parentID == codexRoot.identity)
    }

    @Test("Simulator daemon, helper reparent và Shared/Unattributed độc lập")
    func standaloneAndSharedGroups() {
        let service = observation(
            pid: 10, start: 100, name: "com.apple.CoreSimulator.CoreSimulatorService",
            exePath: "/Library/Developer/PrivateFrameworks/CoreSimulator.framework/Versions/A/XPCServices/com.apple.CoreSimulator.CoreSimulatorService.xpc/Contents/MacOS/com.apple.CoreSimulator.CoreSimulatorService",
            exe: "com.apple.CoreSimulator.CoreSimulatorService"
        )
        let runtimeReparented = observation(
            pid: 11, ppid: 1, start: 120, name: "launchd_sim",
            exePath: "/Library/Developer/CoreSimulator/Volumes/iOS/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS.simruntime/Contents/Resources/RuntimeRoot/usr/libexec/launchd_sim",
            exe: "launchd_sim"
        )
        let helperReparented = observation(
            pid: 12, ppid: 1, start: 140, name: "Code Helper (Renderer)",
            exePath: "/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper (Renderer).app/Contents/MacOS/Code Helper (Renderer)",
            exe: "Code Helper (Renderer)"
        )
        let independentLSP = observation(
            pid: 13, start: 160, name: "sourcekit-lsp",
            exePath: "/Library/Developer/CommandLineTools/usr/bin/sourcekit-lsp",
            exe: "sourcekit-lsp"
        )
        let lldbStandalone = observation(
            pid: 14, start: 165, name: "lldb",
            exePath: "/Library/Developer/CommandLineTools/usr/bin/lldb",
            exe: "lldb"
        )
        let mcp = observation(
            pid: 15, start: 180, name: "mcp-server-github",
            exePath: "/opt/homebrew/bin/mcp-server-github", exe: "mcp-server-github"
        )

        let terminal = observation(
            pid: 20, start: 200, name: "Terminal",
            exePath: "/System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal",
            exe: "Terminal", bundleID: "com.apple.Terminal",
            bundlePath: "/System/Applications/Utilities/Terminal.app"
        )
        let zsh = observation(
            pid: 21, ppid: 20, start: 210, name: "zsh", exePath: "/bin/zsh", exe: "zsh"
        )
        let terminalNode = observation(
            pid: 22, ppid: 21, start: 220, name: "node",
            exePath: "/opt/homebrew/bin/node", exe: "node"
        )
        let slackNode = observation(
            pid: 23, start: 230, name: "node",
            exePath: "/Applications/Slack.app/Contents/Resources/app/node", exe: "node"
        )
        let otherApp = observation(
            pid: 24, start: 240, name: "Notes",
            exePath: "/Applications/Notes.app/Contents/MacOS/Notes", exe: "Notes",
            bundleID: "com.example.notes", bundlePath: "/Applications/Notes.app"
        )
        let otherAppHelper = observation(
            pid: 25, ppid: 24, start: 250, name: "python3",
            exePath: "/opt/homebrew/bin/python3", exe: "python3"
        )

        let observations = [
            service, runtimeReparented, helperReparented, independentLSP, lldbStandalone,
            mcp, terminal, zsh, terminalNode, slackNode, otherApp, otherAppHelper,
        ]
        let result = WorkloadAttributor.attribute(observations: observations, currentUserID: userID)

        #expect(result[service.identity]?.group == .tool(.simulator))
        #expect(result[service.identity]?.confidence == .inferred)
        #expect(result[service.identity]?.role == "CoreSimulator service")
        #expect(result[service.identity]?.reason == "CoreSimulator service")

        #expect(result[runtimeReparented.identity]?.group == .tool(.simulator))
        #expect(result[runtimeReparented.identity]?.confidence == .inferred)
        #expect(result[runtimeReparented.identity]?.parentID == nil)

        #expect(result[helperReparented.identity]?.group == .tool(.vsCode))
        #expect(result[helperReparented.identity]?.confidence == .inferred)
        #expect(result[helperReparented.identity]?.reason == "Inside VS Code bundle")
        #expect(result[helperReparented.identity]?.parentID == nil)

        #expect(result[independentLSP.identity]?.group == .shared)
        #expect(result[independentLSP.identity]?.confidence == .shared)
        #expect(result[independentLSP.identity]?.reason == "Independent toolchain daemon, shared")

        #expect(result[lldbStandalone.identity]?.group == .shared)
        #expect(result[lldbStandalone.identity]?.confidence == .shared)

        #expect(result[mcp.identity]?.group == .shared)
        #expect(result[mcp.identity]?.confidence == .shared)
        #expect(result[mcp.identity]?.role == "MCP server · mcp-server-github")
        #expect(result[mcp.identity]?.reason == "Shared MCP server, client unknown")

        // Shell và Terminal là ngữ cảnh, không phải thành viên workload.
        #expect(result[terminal.identity] == nil)
        #expect(result[zsh.identity] == nil)
        #expect(result[terminalNode.identity]?.group == .unattributed)
        #expect(result[terminalNode.identity]?.confidence == .unknown)
        #expect(result[terminalNode.identity]?.role == "Runtime · node")
        #expect(result[terminalNode.identity]?.reason == "Generic runtime without ownership evidence")

        // Helper của app GUI khác hoặc runtime con của nó không đổ vào Unattributed.
        #expect(result[slackNode.identity] == nil)
        #expect(result[otherApp.identity] == nil)
        #expect(result[otherAppHelper.identity] == nil)
    }

    @Test("Reparent/ancestry không hợp lệ không gán nhầm root và không giữ parentID mồ côi")
    func invalidAncestryAndReparent() {
        let zombieParent = observation(
            pid: 30, start: 100, name: "Xcode", exe: "Xcode", bundleID: "com.apple.dt.Xcode",
            bundlePath: "/Applications/Xcode.app", zombie: true
        )
        let childOfZombie = observation(
            pid: 31, ppid: 30, start: 200, name: "swift-frontend",
            exePath: "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-frontend",
            exe: "swift-frontend"
        )
        let parentBornAfterChild = observation(
            pid: 32, start: 500, name: "Xcode", exe: "Xcode", bundleID: "com.apple.dt.Xcode",
            bundlePath: "/Applications/Xcode.app"
        )
        let childBeforeParent = observation(
            pid: 33, ppid: 32, start: 400, name: "swift-frontend",
            exePath: "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/swift-frontend",
            exe: "swift-frontend"
        )
        let selfParent = observation(
            pid: 34, ppid: 34, start: 600, name: "Xcode", exe: "Xcode",
            bundleID: "com.apple.dt.Xcode", bundlePath: "/Applications/Xcode.app"
        )
        let missingParentSourceKit = observation(
            pid: 35, ppid: 999, start: 700, name: "sourcekit-lsp",
            exePath: "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/sourcekit-lsp",
            exe: "sourcekit-lsp"
        )

        let result = WorkloadAttributor.attribute(
            observations: [zombieParent, childOfZombie, parentBornAfterChild, childBeforeParent, selfParent, missingParentSourceKit],
            currentUserID: userID
        )

        #expect(result[zombieParent.identity] == nil)
        #expect(result[childOfZombie.identity]?.group == .shared)
        #expect(result[childOfZombie.identity]?.confidence == .shared)
        #expect(result[childOfZombie.identity]?.parentID == nil)

        #expect(result[parentBornAfterChild.identity]?.group == .tool(.xcode))
        #expect(result[childBeforeParent.identity]?.group == .shared)
        #expect(result[childBeforeParent.identity]?.confidence == .shared)
        #expect(result[childBeforeParent.identity]?.parentID == nil)

        #expect(result[selfParent.identity]?.group == .tool(.xcode))
        #expect(result[selfParent.identity]?.isRoot == true)
        #expect(result[selfParent.identity]?.parentID == nil)

        #expect(result[missingParentSourceKit.identity]?.group == .shared)
        #expect(result[missingParentSourceKit.identity]?.parentID == nil)
    }

    @Test("PID reuse trong cùng lượt quét, user khác, zombie và biên bundle/path")
    func pidReuseAndOwnershipBoundaries() {
        let firstInstance = observation(
            pid: 50, start: 100, name: "Xcode", exe: "Xcode",
            bundleID: "com.apple.dt.Xcode", bundlePath: "/Applications/Xcode.app"
        )
        let reusedPID = observation(
            pid: 50, start: 200, name: "Visual Studio Code", exe: "Electron",
            bundleID: "com.microsoft.VSCode", bundlePath: "/Applications/Visual Studio Code.app"
        )
        let otherUserXcode = observation(
            pid: 51, start: 300, name: "Xcode", exe: "Xcode",
            bundleID: "com.apple.dt.Xcode", bundlePath: "/Applications/Xcode.app",
            uid: otherUserID
        )
        let zombieXcode = observation(
            pid: 52, start: 350, name: "Xcode", exe: "Xcode",
            bundleID: "com.apple.dt.Xcode", bundlePath: "/Applications/Xcode.app",
            zombie: true
        )
        let lookalikePath = observation(
            pid: 53, start: 400, name: "my-tool",
            exePath: "/Applications/Xcode.app.bak/Contents/MacOS/my-tool", exe: "my-tool"
        )
        let codexInsideForeignApp = observation(
            pid: 54, start: 450, name: "codex",
            exePath: "/Applications/SomeTool.app/Contents/MacOS/codex", exe: "codex"
        )
        let codexInsideOwnApp = observation(
            pid: 55, start: 500, name: "codex",
            exePath: "/Applications/Codex.app/Contents/MacOS/codex", exe: "codex"
        )

        let result = WorkloadAttributor.attribute(
            observations: [
                firstInstance, reusedPID, otherUserXcode, zombieXcode,
                lookalikePath, codexInsideForeignApp, codexInsideOwnApp,
            ],
            currentUserID: userID
        )

        #expect(result.count == 2)
        #expect(result[firstInstance.identity]?.group == .tool(.xcode))
        #expect(result[identity(pid: 50, start: 200)] == nil)
        #expect(result[otherUserXcode.identity] == nil)
        #expect(result[zombieXcode.identity] == nil)
        #expect(result[lookalikePath.identity] == nil)
        #expect(result[codexInsideForeignApp.identity] == nil)
        #expect(result[codexInsideOwnApp.identity]?.group == .tool(.codex))
        #expect(result[codexInsideOwnApp.identity]?.confidence == .exact)
    }

    @Test("Nhãn hiển thị được làm sạch control character và giới hạn độ dài")
    func sanitizedLabels() {
        #expect(
            WorkloadAttributor.sanitized("  swift-frontend\n--flag\t\u{0007}x  ", maxLength: 40)
                == "swift-frontend --flag x"
        )
        #expect(WorkloadAttributor.sanitized("\n\t  ", maxLength: 40) == "Process")
        #expect(WorkloadAttributor.sanitized("abcdefghij", maxLength: 4) == "abcd")
    }
}
