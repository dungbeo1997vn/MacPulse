import Foundation
import Testing
@testable import MacPulse

@MainActor
private final class StubForceQuitHandle: ForceQuitApplicationHandle {
    let pid: Int32
    var bundleIdentifier: String?
    var executableName: String?
    var isRegularActivationPolicy: Bool
    var isTerminated: Bool
    var isSameUser: Bool
    var isSystemProcess: Bool
    var isSystemApplication: Bool
    var startTimeTicks: UInt64?
    var alive: Bool
    var requestResult: Bool
    var onForceTerminate: (() -> Void)?
    var checksUntilDeath: Int?
    private var aliveChecks = 0
    private(set) var forceTerminateCalls = 0

    init(
        pid: Int32 = 200,
        bundleIdentifier: String? = "com.example.app",
        executableName: String? = "Example",
        startTimeTicks: UInt64? = 1_000,
        isRegularActivationPolicy: Bool = true,
        isTerminated: Bool = false,
        isSameUser: Bool = true,
        isSystemProcess: Bool = false,
        isSystemApplication: Bool = false,
        alive: Bool = true,
        requestResult: Bool = true
    ) {
        self.pid = pid
        self.bundleIdentifier = bundleIdentifier
        self.executableName = executableName
        self.startTimeTicks = startTimeTicks
        self.isRegularActivationPolicy = isRegularActivationPolicy
        self.isTerminated = isTerminated
        self.isSameUser = isSameUser
        self.isSystemProcess = isSystemProcess
        self.isSystemApplication = isSystemApplication
        self.alive = alive
        self.requestResult = requestResult
    }

    var isOriginalInstanceAlive: Bool {
        if alive { return true }
        guard let checksUntilDeath else { return false }
        aliveChecks += 1
        return aliveChecks < checksUntilDeath
    }

    func requestForceTerminate() -> Bool {
        forceTerminateCalls += 1
        onForceTerminate?()
        return requestResult
    }
}

@MainActor
@Suite("ForceQuitService")
struct ForceQuitServiceTests {
    private func target(
        pid: Int32 = 200,
        start: UInt64? = 1_000,
        name: String = "Example",
        bundleID: String? = "com.example.app",
        executableName: String? = "Example"
    ) -> ForceQuitTarget {
        ForceQuitTarget(
            instanceID: AppInstanceID(pid: pid, startTimeTicks: start, bundleIdentifier: bundleID),
            pid: pid,
            name: name,
            bundleIdentifier: bundleID,
            executableName: executableName
        )
    }

    private func service(
        handles: [Int32: StubForceQuitHandle],
        currentPID: Int32 = 999,
        currentBundleIdentifier: String? = "local.macpulse.app",
        pollInterval: Duration = .milliseconds(1),
        timeout: Duration = .milliseconds(5),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { _ in }
    ) -> ForceQuitService {
        ForceQuitService(
            resolve: { pid in handles[pid] },
            currentPID: currentPID,
            currentBundleIdentifier: currentBundleIdentifier,
            pollInterval: pollInterval,
            timeout: timeout,
            sleep: sleep
        )
    }

    private func expectRefused(
        _ outcome: ForceQuitOutcome,
        contains expected: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        guard case .refused(let message) = outcome else {
            Issue.record("Mong đợi .refused, nhận \(outcome)", sourceLocation: sourceLocation)
            return
        }
        #expect(message.contains(expected), sourceLocation: sourceLocation)
    }

    @Test("Menu dùng target từ app và chỉ hiện khi policy cho phép")
    func targetAndMenuEligibility() {
        let handle = StubForceQuitHandle()
        let service = service(handles: [200: handle])
        let app = AppUsage(
            id: AppInstanceID(pid: 200, startTimeTicks: 1_000, bundleIdentifier: "com.example.app"),
            pid: 200,
            name: "Example",
            bundleIdentifier: "com.example.app",
            executableName: "Example",
            iconPNGData: nil,
            cpu: .unavailable(.warmingUp, unit: OverviewEngine.cpuUnit, source: "fixture"),
            footprint: .unavailable(.warmingUp, unit: "bytes", source: "fixture")
        )

        let target = service.target(for: app)
        #expect(target.instanceID == app.id)
        #expect(target.pid == 200)
        #expect(target.name == "Example")
        #expect(target.bundleIdentifier == "com.example.app")
        #expect(target.executableName == "Example")
        #expect(service.eligibility(for: app) == .allowed)
        #expect(service.eligibility(for: target) == .allowed)
    }

    @Test("Eligibility từ chối app đã thoát, thiếu/sai danh tính và policy")
    func eligibilityDenials() {
        let baseTarget = target()

        #expect(service(handles: [:]).eligibility(for: baseTarget) == .denied(.terminated))

        let terminated = StubForceQuitHandle(isTerminated: true)
        #expect(service(handles: [200: terminated]).eligibility(for: baseTarget) == .denied(.terminated))

        let wrongStart = StubForceQuitHandle(startTimeTicks: 999)
        #expect(service(handles: [200: wrongStart]).eligibility(for: baseTarget) == .denied(.missingIdentity))

        let noStart = StubForceQuitHandle(startTimeTicks: nil)
        #expect(service(handles: [200: noStart]).eligibility(for: baseTarget) == .denied(.missingIdentity))
        #expect(service(handles: [200: StubForceQuitHandle()]).eligibility(for: target(pid: 200, start: nil)) == .denied(.missingIdentity))

        let wrongBundle = StubForceQuitHandle(bundleIdentifier: "com.other.app")
        #expect(service(handles: [200: wrongBundle]).eligibility(for: baseTarget) == .denied(.missingIdentity))

        let wrongExecutable = StubForceQuitHandle(executableName: "Other")
        #expect(service(handles: [200: wrongExecutable]).eligibility(for: baseTarget) == .denied(.missingIdentity))

        let systemApp = StubForceQuitHandle(isSystemApplication: true)
        #expect(service(handles: [200: systemApp]).eligibility(for: baseTarget) == .denied(.systemApplication))

        let backgroundOnly = StubForceQuitHandle(isRegularActivationPolicy: false)
        #expect(service(handles: [200: backgroundOnly]).eligibility(for: baseTarget) == .denied(.notGUIApplication))

        let otherUser = StubForceQuitHandle(isSameUser: false)
        #expect(service(handles: [200: otherUser]).eligibility(for: baseTarget) == .denied(.otherUser))

        let selfBundle = StubForceQuitHandle(bundleIdentifier: "local.macpulse.app")
        #expect(
            service(handles: [200: selfBundle]).eligibility(
                for: target(bundleID: "local.macpulse.app")
            ) == .denied(.currentApplication)
        )
        let selfPID = StubForceQuitHandle()
        #expect(
            service(handles: [200: selfPID], currentPID: 200).eligibility(for: baseTarget)
                == .denied(.currentApplication)
        )
    }

    @Test("Confirm gửi forceTerminate và báo terminated khi instance gốc biến mất")
    func confirmObservedTermination() async {
        let handle = StubForceQuitHandle()
        handle.onForceTerminate = { [handle] in handle.alive = false }
        let service = service(handles: [200: handle])

        let outcome = await service.confirm(target())
        #expect(outcome == .terminated)
        #expect(handle.forceTerminateCalls == 1)
    }

    @Test("Confirm theo dõi poll đến khi instance tắt hẳn")
    func confirmPollsUntilDeath() async {
        let handle = StubForceQuitHandle()
        handle.onForceTerminate = { [handle] in
            handle.alive = false
            handle.checksUntilDeath = 3
        }
        let service = service(handles: [200: handle])

        let outcome = await service.confirm(target())
        #expect(outcome == .terminated)
        #expect(handle.forceTerminateCalls == 1)
    }

    @Test("Confirm trả alreadyExited/identityMismatch trước khi gửi lệnh")
    func confirmPreflightFailures() async {
        #expect(await service(handles: [:]).confirm(target()) == .alreadyExited)

        let exitedMatching = StubForceQuitHandle(isTerminated: true, alive: false)
        #expect(await service(handles: [200: exitedMatching]).confirm(target()) == .alreadyExited)
        #expect(exitedMatching.forceTerminateCalls == 0)

        let exitedWrongBundle = StubForceQuitHandle(
            bundleIdentifier: "com.other.app", isTerminated: true, alive: false
        )
        #expect(await service(handles: [200: exitedWrongBundle]).confirm(target()) == .identityMismatch)
        #expect(exitedWrongBundle.forceTerminateCalls == 0)

        let wrongStart = StubForceQuitHandle(startTimeTicks: 999)
        #expect(await service(handles: [200: wrongStart]).confirm(target()) == .identityMismatch)
        #expect(wrongStart.forceTerminateCalls == 0)

        let wrongBundle = StubForceQuitHandle(bundleIdentifier: "com.other.app")
        #expect(await service(handles: [200: wrongBundle]).confirm(target()) == .identityMismatch)
        #expect(wrongBundle.forceTerminateCalls == 0)

        let wrongExecutable = StubForceQuitHandle(executableName: "Other")
        #expect(await service(handles: [200: wrongExecutable]).confirm(target()) == .identityMismatch)
        #expect(wrongExecutable.forceTerminateCalls == 0)

        let targetWithoutStart = target(start: nil)
        let live = StubForceQuitHandle()
        #expect(await service(handles: [200: live]).confirm(targetWithoutStart) == .identityMismatch)
        #expect(live.forceTerminateCalls == 0)

        let alreadyDeadButNotTerminated = StubForceQuitHandle(alive: false)
        #expect(await service(handles: [200: alreadyDeadButNotTerminated]).confirm(target()) == .alreadyExited)
        #expect(alreadyDeadButNotTerminated.forceTerminateCalls == 0)
    }

    @Test("Confirm không gửi lệnh khi policy từ chối")
    func confirmPolicyRefusals() async {
        let systemApp = StubForceQuitHandle(isSystemApplication: true)
        await expectRefused(
            service(handles: [200: systemApp]).confirm(target()),
            contains: ForceQuitDenialReason.systemApplication.message
        )
        #expect(systemApp.forceTerminateCalls == 0)

        let notGUI = StubForceQuitHandle(isRegularActivationPolicy: false)
        await expectRefused(
            service(handles: [200: notGUI]).confirm(target()),
            contains: ForceQuitDenialReason.notGUIApplication.message
        )
        #expect(notGUI.forceTerminateCalls == 0)

        let otherUser = StubForceQuitHandle(isSameUser: false)
        await expectRefused(
            service(handles: [200: otherUser]).confirm(target()),
            contains: ForceQuitDenialReason.otherUser.message
        )
        #expect(otherUser.forceTerminateCalls == 0)

        let systemProcess = StubForceQuitHandle(isSystemProcess: true)
        await expectRefused(
            service(handles: [200: systemProcess]).confirm(target()),
            contains: ForceQuitDenialReason.systemProcess.message
        )
        #expect(systemProcess.forceTerminateCalls == 0)

        let currentApp = StubForceQuitHandle(bundleIdentifier: "local.macpulse.app")
        await expectRefused(
            service(handles: [200: currentApp]).confirm(target(bundleID: "local.macpulse.app")),
            contains: ForceQuitDenialReason.currentApplication.message
        )
        #expect(currentApp.forceTerminateCalls == 0)

        let currentPID = StubForceQuitHandle()
        await expectRefused(
            service(handles: [200: currentPID], currentPID: 200).confirm(target()),
            contains: ForceQuitDenialReason.currentApplication.message
        )
        #expect(currentPID.forceTerminateCalls == 0)
    }

    @Test("Confirm báo lỗi khi macOS từ chối, hết thời gian hoặc task bị dừng")
    func confirmRefusedOutcomes() async {
        let refused = StubForceQuitHandle(requestResult: false)
        await expectRefused(
            service(handles: [200: refused]).confirm(target()),
            contains: "macOS refused the force quit request for Example."
        )
        #expect(refused.forceTerminateCalls == 1)

        let diedDespiteRefusal = StubForceQuitHandle(requestResult: false)
        diedDespiteRefusal.onForceTerminate = { [diedDespiteRefusal] in diedDespiteRefusal.alive = false }
        #expect(await service(handles: [200: diedDespiteRefusal]).confirm(target()) == .alreadyExited)
        #expect(diedDespiteRefusal.forceTerminateCalls == 1)

        let stubborn = StubForceQuitHandle()
        let timeoutOutcome = await service(
            handles: [200: stubborn],
            pollInterval: .milliseconds(1),
            timeout: .milliseconds(3)
        ).confirm(target())
        expectRefused(timeoutOutcome, contains: "macOS did not stop Example after")
        if case .refused(let message) = timeoutOutcome {
            #expect(message.contains("seconds"))
        }
        #expect(stubborn.forceTerminateCalls == 1)

        let cancelled = StubForceQuitHandle()
        let cancelledService = service(
            handles: [200: cancelled],
            sleep: { _ in throw CancellationError() }
        )
        await expectRefused(
            cancelledService.confirm(target()),
            contains: "Stopped waiting for Example to force quit."
        )
        #expect(cancelled.forceTerminateCalls == 1)
    }
}
