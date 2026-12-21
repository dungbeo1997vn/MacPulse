import Foundation
import Testing
@testable import MacPulse

@Suite("ForceQuitPolicy")
struct ForceQuitPolicyTests {
    private func candidate(
        pid: Int32 = 200,
        bundleIdentifier: String? = "com.example.app",
        executableName: String? = "Example",
        isRegularActivationPolicy: Bool = true,
        isTerminated: Bool = false,
        isSameUser: Bool = true,
        isSystemProcess: Bool = false,
        isSystemApplication: Bool = false,
        startTimeTicks: UInt64? = 1_000
    ) -> ForceQuitCandidate {
        ForceQuitCandidate(
            pid: pid,
            bundleIdentifier: bundleIdentifier,
            executableName: executableName,
            isRegularActivationPolicy: isRegularActivationPolicy,
            isTerminated: isTerminated,
            isSameUser: isSameUser,
            isSystemProcess: isSystemProcess,
            isSystemApplication: isSystemApplication,
            startTimeTicks: startTimeTicks
        )
    }

    private func eligibility(
        _ candidate: ForceQuitCandidate,
        currentPID: Int32 = 999,
        currentBundleIdentifier: String? = "local.macpulse.app"
    ) -> ForceQuitEligibility {
        ForceQuitPolicy.eligibility(
            candidate,
            currentPID: currentPID,
            currentBundleIdentifier: currentBundleIdentifier
        )
    }

    @Test("App GUI thường của cùng user được phép; app com.apple.* không bị chặn chung")
    func allowedCases() {
        #expect(eligibility(candidate()) == .allowed)
        #expect(eligibility(candidate(bundleIdentifier: "com.apple.dt.Xcode", executableName: "Xcode")) == .allowed)
        #expect(eligibility(candidate(bundleIdentifier: nil, executableName: "MyTool")) == .allowed)
    }

    @Test("Từ chối app đã thoát, tiến trình hệ thống và chính MacPulse")
    func terminatedSystemAndSelf() {
        #expect(eligibility(candidate(isTerminated: true)) == .denied(.terminated))
        #expect(eligibility(candidate(pid: 1)) == .denied(.systemProcess))
        #expect(eligibility(candidate(pid: 0)) == .denied(.systemProcess))
        #expect(eligibility(candidate(pid: -1)) == .denied(.systemProcess))
        #expect(eligibility(candidate(isSystemProcess: true)) == .denied(.systemProcess))
        #expect(eligibility(candidate(pid: 999), currentPID: 999) == .denied(.currentApplication))
        #expect(eligibility(
            candidate(bundleIdentifier: "local.macpulse.app"),
            currentBundleIdentifier: "local.macpulse.app"
        ) == .denied(.currentApplication))
        // Bundle ID rỗng/không có không được dùng để nhận nhầm app hiện tại.
        #expect(eligibility(
            candidate(bundleIdentifier: nil),
            currentBundleIdentifier: ""
        ) == .allowed)
    }

    @Test("Từ chối app không phải GUI thường, khác user, app /System và thiếu danh tính")
    func policyDenials() {
        #expect(eligibility(candidate(isRegularActivationPolicy: false)) == .denied(.notGUIApplication))
        #expect(eligibility(candidate(isSameUser: false)) == .denied(.otherUser))
        #expect(eligibility(candidate(isSystemApplication: true)) == .denied(.systemApplication))
        #expect(eligibility(candidate(startTimeTicks: nil)) == .denied(.missingIdentity))
    }

    @Test("Thông điệp từ chối không rỗng và mô tả đúng lý do")
    func denialMessages() {
        #expect(ForceQuitDenialReason.terminated.message == "The application exited before the action.")
        #expect(ForceQuitDenialReason.systemProcess.message == "Cannot force quit a system process.")
        #expect(ForceQuitDenialReason.currentApplication.message == "Cannot force quit MacPulse.")
        #expect(ForceQuitDenialReason.notGUIApplication.message == "Only regular GUI applications are eligible.")
        #expect(ForceQuitDenialReason.otherUser.message == "The process belongs to another user.")
        #expect(ForceQuitDenialReason.systemApplication.message == "System applications are not eligible.")
        #expect(ForceQuitDenialReason.missingIdentity.message == "Could not verify the process identity.")
        for reason in [
            ForceQuitDenialReason.terminated, .systemProcess, .currentApplication,
            .notGUIApplication, .otherUser, .systemApplication, .missingIdentity,
        ] {
            #expect(!reason.message.isEmpty)
            #expect(ForceQuitEligibility.denied(reason).isAllowed == false)
        }
        #expect(ForceQuitEligibility.allowed.isAllowed)
    }

    @Test("Outcome có tiêu đề và thông điệp nêu tên app")
    func outcomeMessages() {
        let target = ForceQuitTarget(
            instanceID: AppInstanceID(pid: 200, startTimeTicks: 1_000, bundleIdentifier: "com.example.app"),
            pid: 200,
            name: "Example",
            bundleIdentifier: "com.example.app",
            executableName: "Example"
        )
        #expect(ForceQuitOutcome.terminated.title == "Force Quit Complete")
        #expect(ForceQuitOutcome.terminated.message(for: target) == "Example was force quit.")
        #expect(ForceQuitOutcome.alreadyExited.message(for: target) == "Example exited before the action was sent.")
        #expect(ForceQuitOutcome.identityMismatch.message(for: target).contains("Example"))
        #expect(ForceQuitOutcome.refused("Reason").message(for: target) == "Reason")
        #expect(ForceQuitOutcome.refused("Reason").title == "Force Quit Failed")
    }
}
