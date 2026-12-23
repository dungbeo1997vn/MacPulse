import Darwin
import Foundation
import Testing
@testable import MacPulse

@Suite("AppOwnershipResolver")
struct AppOwnershipResolverTests {
    private let userID = getuid()

    private func observation(
        pid: Int32,
        ppid: Int32 = 1,
        start: UInt64,
        name: String,
        exePath: String? = nil,
        exe: String? = nil,
        uid: uid_t? = nil,
        zombie: Bool = false
    ) -> ProcessObservation {
        ProcessObservation(
            pid: pid,
            ppid: ppid,
            startTimeMicros: start,
            name: name,
            executablePath: exePath,
            executableName: exe,
            uid: uid ?? userID,
            isZombie: zombie
        )
    }

    private func app(
        pid: Int32,
        name: String,
        bundleID: String?,
        bundlePath: String?,
        executable: String?
    ) -> RunningAppMetadata {
        RunningAppMetadata(
            pid: pid,
            bundleIdentifier: bundleID,
            bundlePath: bundlePath,
            displayName: name,
            executableName: executable,
            iconPNGData: nil
        )
    }

    @Test("Gom main, helper trong bundle, tiến trình con; dừng ở shell")
    func aggregatesBundledHelpersAndChildren() {
        let xcode = app(
            pid: 100, name: "Xcode", bundleID: "com.apple.dt.Xcode",
            bundlePath: "/Applications/Xcode.app", executable: "Xcode"
        )
        let terminal = app(
            pid: 200, name: "Terminal", bundleID: "com.apple.Terminal",
            bundlePath: "/System/Applications/Utilities/Terminal.app", executable: "Terminal"
        )
        let vscode = app(
            pid: 300, name: "Visual Studio Code", bundleID: "com.microsoft.VSCode",
            bundlePath: "/Applications/Visual Studio Code.app", executable: "Electron"
        )
        let deviceHub = app(
            pid: 400, name: "Device Hub", bundleID: "com.apple.dt.DeviceHub",
            bundlePath: "/Applications/Xcode.app/Contents/Applications/DeviceHub.app",
            executable: "Device Hub"
        )

        let xcodeMain = observation(
            pid: 100, start: 100, name: "Xcode",
            exePath: "/Applications/Xcode.app/Contents/MacOS/Xcode", exe: "Xcode"
        )
        let xcodeHelper = observation(
            pid: 101, ppid: 1, start: 110, name: "SourceKitService",
            exePath: "/Applications/Xcode.app/Contents/SharedFrameworks/SourceKit.framework/Versions/A/XPCServices/SourceKitService.xpc/Contents/MacOS/SourceKitService",
            exe: "SourceKitService"
        )
        let compiler = observation(
            pid: 102, ppid: 100, start: 120, name: "swift-frontend",
            exePath: "/opt/homebrew/bin/swift-frontend", exe: "swift-frontend"
        )
        let deviceMain = observation(
            pid: 400, start: 130, name: "Device Hub",
            exePath: "/Applications/Xcode.app/Contents/Applications/DeviceHub.app/Contents/MacOS/Device Hub",
            exe: "Device Hub"
        )
        let deviceHelper = observation(
            pid: 401, ppid: 400, start: 140, name: "Device Hub Helper",
            exePath: "/Applications/Xcode.app/Contents/Applications/DeviceHub.app/Contents/Frameworks/Helper.app/Contents/MacOS/Helper",
            exe: "Helper"
        )

        let terminalMain = observation(
            pid: 200, start: 200, name: "Terminal",
            exePath: "/System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal",
            exe: "Terminal"
        )
        let shell = observation(
            pid: 201, ppid: 200, start: 210, name: "zsh", exePath: "/bin/zsh", exe: "zsh"
        )
        let shellChild = observation(
            pid: 202, ppid: 201, start: 220, name: "node",
            exePath: "/opt/homebrew/bin/node", exe: "node"
        )

        let vscodeMain = observation(
            pid: 300, start: 300, name: "Visual Studio Code",
            exePath: "/Applications/Visual Studio Code.app/Contents/MacOS/Electron",
            exe: "Electron"
        )
        let renderer = observation(
            pid: 301, ppid: 300, start: 310, name: "Code Helper (Renderer)",
            exePath: "/Applications/Visual Studio Code.app/Contents/Frameworks/Code Helper (Renderer).app/Contents/MacOS/Code Helper (Renderer)",
            exe: "Code Helper (Renderer)"
        )
        let node = observation(
            pid: 302, ppid: 301, start: 320, name: "node",
            exePath: "/opt/homebrew/bin/node", exe: "node"
        )

        let observations = [
            xcodeMain, xcodeHelper, compiler, deviceMain, deviceHelper,
            terminalMain, shell, shellChild,
            vscodeMain, renderer, node,
        ]
        let result = AppOwnershipResolver.resolve(
            observations: observations,
            apps: [xcode, terminal, vscode, deviceHub],
            currentUserID: userID
        )

        #expect(result.ownerPIDByIdentity[xcodeMain.identity] == 100)
        #expect(result.ownerPIDByIdentity[xcodeHelper.identity] == 100)
        #expect(result.ownerPIDByIdentity[compiler.identity] == 100)
        #expect(result.ownerPIDByIdentity[deviceMain.identity] == 400)
        #expect(result.ownerPIDByIdentity[deviceHelper.identity] == 400)

        #expect(result.ownerPIDByIdentity[terminalMain.identity] == 200)
        #expect(result.ownerPIDByIdentity[shell.identity] == nil)
        #expect(result.ownerPIDByIdentity[shellChild.identity] == nil)

        #expect(result.ownerPIDByIdentity[vscodeMain.identity] == 300)
        #expect(result.ownerPIDByIdentity[renderer.identity] == 300)
        #expect(result.ownerPIDByIdentity[node.identity] == 300)

        #expect(result.mainIdentityByAppPID[100] == xcodeMain.identity)
        #expect(result.mainIdentityByAppPID[400] == deviceMain.identity)
        #expect(result.mainIdentityByAppPID[300] == vscodeMain.identity)
    }

    @Test("Simulator runtime thuộc app Simulator khi app đang chạy; không có app thì bỏ")
    func simulatorRuntimeOwnership() {
        let simulator = app(
            pid: 500, name: "Simulator", bundleID: "com.apple.iphonesimulator",
            bundlePath: "/Applications/Xcode.app/Contents/Developer/Applications/Simulator.app",
            executable: "Simulator"
        )
        let simulatorMain = observation(
            pid: 500, start: 500, name: "Simulator",
            exePath: "/Applications/Xcode.app/Contents/Developer/Applications/Simulator.app/Contents/MacOS/Simulator",
            exe: "Simulator"
        )
        let runtime = observation(
            pid: 501, ppid: 1, start: 510, name: "launchd_sim",
            exePath: "/Library/Developer/CoreSimulator/Volumes/iOS/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS.simruntime/Contents/Resources/RuntimeRoot/usr/libexec/launchd_sim",
            exe: "launchd_sim"
        )
        let service = observation(
            pid: 502, ppid: 1, start: 520, name: "CoreSimulatorService",
            exePath: "/Library/Developer/PrivateFrameworks/CoreSimulator.framework/Versions/A/XPCServices/com.apple.CoreSimulator.CoreSimulatorService.xpc/Contents/MacOS/com.apple.CoreSimulator.CoreSimulatorService",
            exe: "com.apple.CoreSimulator.CoreSimulatorService"
        )

        let withSimulator = AppOwnershipResolver.resolve(
            observations: [simulatorMain, runtime, service],
            apps: [simulator],
            currentUserID: userID
        )
        #expect(withSimulator.ownerPIDByIdentity[simulatorMain.identity] == 500)
        #expect(withSimulator.ownerPIDByIdentity[runtime.identity] == 500)
        #expect(withSimulator.ownerPIDByIdentity[service.identity] == 500)

        let withoutSimulator = AppOwnershipResolver.resolve(
            observations: [runtime, service],
            apps: [],
            currentUserID: userID
        )
        #expect(withoutSimulator.ownerPIDByIdentity.isEmpty)
        #expect(withoutSimulator.mainIdentityByAppPID.isEmpty)
    }

    @Test("PID reuse, zombie và tiến trình user khác không bị gán nhầm")
    func rejectsMismatchedAndIneligibleProcesses() {
        let appMetadata = app(
            pid: 600, name: "Example", bundleID: "com.example.app",
            bundlePath: "/Applications/Example.app", executable: "Example"
        )
        let notMatching = observation(
            pid: 600, start: 600, name: "Other",
            exePath: "/usr/bin/other", exe: "Other"
        )
        let zombie = observation(
            pid: 700, start: 700, name: "Example",
            exePath: "/Applications/Example.app/Contents/MacOS/Example", exe: "Example",
            zombie: true
        )
        let otherUser = observation(
            pid: 800, start: 800, name: "Example",
            exePath: "/Applications/Example.app/Contents/MacOS/Example", exe: "Example",
            uid: userID &+ 1
        )
        let result = AppOwnershipResolver.resolve(
            observations: [notMatching, zombie, otherUser],
            apps: [appMetadata],
            currentUserID: userID
        )
        #expect(result.mainIdentityByAppPID.isEmpty)
        #expect(result.ownerPIDByIdentity.isEmpty)
    }
}
