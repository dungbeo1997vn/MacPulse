import AppKit
import Darwin
import Foundation

/// Bề mặt tối thiểu của một app đang chạy cho Force Quit. Tách protocol để
/// test toàn bộ luồng xác nhận/kết quả mà không gọi `forceTerminate()` thật.
@MainActor
protocol ForceQuitApplicationHandle: AnyObject {
    var pid: Int32 { get }
    var bundleIdentifier: String? { get }
    var executableName: String? { get }
    var isRegularActivationPolicy: Bool { get }
    var isTerminated: Bool { get }
    var isSameUser: Bool { get }
    var isSystemProcess: Bool { get }
    var isSystemApplication: Bool { get }
    var startTimeTicks: UInt64? { get }
    /// Cùng instance ban đầu còn sống (kiểm tra lại start time, không chỉ PID).
    var isOriginalInstanceAlive: Bool { get }
    func requestForceTerminate() -> Bool
}

/// Bọc `NSRunningApplication` thật. Mọi kiểm tra danh tính lấy từ metadata
/// tối thiểu (PID, start time, bundle ID, executable, uid, cờ hệ thống).
@MainActor
final class RunningForceQuitApplication: ForceQuitApplicationHandle {
    private let application: NSRunningApplication
    let pid: Int32
    let bundleIdentifier: String?
    let executableName: String?
    let isRegularActivationPolicy: Bool
    let isSameUser: Bool
    let isSystemProcess: Bool
    let isSystemApplication: Bool
    let startTimeTicks: UInt64?

    init?(pid: Int32) {
        guard pid > 0, let application = NSRunningApplication(processIdentifier: pid) else {
            return nil
        }
        let metadata = ProcessTreeReader.metadata(pid: pid)
        self.application = application
        self.pid = pid
        bundleIdentifier = Self.nonEmpty(application.bundleIdentifier)
        executableName = Self.nonEmpty(application.executableURL?.lastPathComponent)
        isRegularActivationPolicy = application.activationPolicy == .regular
        isSameUser = metadata?.uid == getuid()
        isSystemProcess = metadata?.isSystemProcess ?? false
        let bundlePath = application.bundleURL?.path ?? ""
        let executablePath = application.executableURL?.path ?? ""
        isSystemApplication = bundlePath.hasPrefix("/System/")
            || (application.bundleURL == nil && executablePath.hasPrefix("/System/"))
        startTimeTicks = ProcessUsageReader.startTimeTicks(pid: pid)
    }

    var isTerminated: Bool {
        application.isTerminated
    }

    var isOriginalInstanceAlive: Bool {
        guard !application.isTerminated, let expected = startTimeTicks else { return false }
        guard let current = ProcessUsageReader.startTimeTicks(pid: pid) else { return false }
        return current == expected
    }

    func requestForceTerminate() -> Bool {
        application.forceTerminate()
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        return value
    }
}

/// Xác minh lại đúng instance trước khi gửi `forceTerminate()` và theo dõi
/// kết quả thoát thực tế. Chỉ dùng cho app GUI do người dùng chọn trong menu;
/// không được gọi từ cảnh báo hay cho tiến trình con/nhóm.
@MainActor
final class ForceQuitService {
    typealias Resolver = @MainActor (Int32) -> (any ForceQuitApplicationHandle)?

    private let resolve: Resolver
    private let currentPID: Int32
    private let currentBundleIdentifier: String?
    private let sleep: @Sendable (Duration) async throws -> Void
    private let pollInterval: Duration
    private let timeout: Duration

    static let live = ForceQuitService(
        resolve: { pid in RunningForceQuitApplication(pid: pid) },
        currentPID: getpid(),
        currentBundleIdentifier: Bundle.main.bundleIdentifier
    )

    init(
        resolve: @escaping Resolver,
        currentPID: Int32,
        currentBundleIdentifier: String?,
        pollInterval: Duration = .milliseconds(50),
        timeout: Duration = .seconds(3),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { duration in
            try await ContinuousClock().sleep(for: duration)
        }
    ) {
        self.resolve = resolve
        self.currentPID = currentPID
        self.currentBundleIdentifier = currentBundleIdentifier
        self.pollInterval = pollInterval
        self.timeout = timeout
        self.sleep = sleep
    }

    func target(for app: AppUsage) -> ForceQuitTarget {
        ForceQuitTarget(app: app)
    }

    /// Dùng để quyết định có hiện mục menu Force Quit… trên một dòng app không.
    func eligibility(for app: AppUsage) -> ForceQuitEligibility {
        eligibility(for: ForceQuitTarget(app: app))
    }

    func eligibility(for target: ForceQuitTarget) -> ForceQuitEligibility {
        guard let handle = resolve(target.pid) else { return .denied(.terminated) }
        if handle.isTerminated { return .denied(.terminated) }
        guard let expected = target.instanceID.startTimeTicks,
              let live = handle.startTimeTicks, live == expected,
              Self.matchesMetadata(handle, target) else {
            return .denied(.missingIdentity)
        }
        return ForceQuitPolicy.eligibility(
            candidate(from: handle),
            currentPID: currentPID,
            currentBundleIdentifier: currentBundleIdentifier
        )
    }

    /// Gọi sau khi người dùng bấm Force Quit trong hộp xác nhận.
    func confirm(_ target: ForceQuitTarget) async -> ForceQuitOutcome {
        guard let handle = resolve(target.pid) else { return .alreadyExited }
        if handle.isTerminated {
            return Self.matchesMetadata(handle, target) ? .alreadyExited : .identityMismatch
        }
        guard let expected = target.instanceID.startTimeTicks,
              let live = handle.startTimeTicks, live == expected,
              Self.matchesMetadata(handle, target) else {
            return .identityMismatch
        }

        let eligibility = ForceQuitPolicy.eligibility(
            candidate(from: handle),
            currentPID: currentPID,
            currentBundleIdentifier: currentBundleIdentifier
        )
        if case .denied(let reason) = eligibility {
            return reason == .terminated ? .alreadyExited : .refused(reason.message)
        }

        // Kiểm tra lần cuối ngay trước khi gửi; nếu tiến trình đã thoát hoặc
        // PID bị tái sử dụng thì không gửi lệnh.
        guard handle.isOriginalInstanceAlive else { return .alreadyExited }
        guard handle.requestForceTerminate() else {
            if !handle.isOriginalInstanceAlive { return .alreadyExited }
            return .refused("macOS refused the force quit request for \(target.name).")
        }

        var waited = Duration.zero
        while true {
            if !handle.isOriginalInstanceAlive { return .terminated }
            if waited >= timeout { break }
            do {
                try await sleep(pollInterval)
            } catch {
                return .refused("Stopped waiting for \(target.name) to force quit.")
            }
            waited += pollInterval
        }
        if handle.isOriginalInstanceAlive {
            return .refused("macOS did not stop \(target.name) after \(timeoutText).")
        }
        return .terminated
    }

    private func candidate(from handle: any ForceQuitApplicationHandle) -> ForceQuitCandidate {
        ForceQuitCandidate(
            pid: handle.pid,
            bundleIdentifier: handle.bundleIdentifier,
            executableName: handle.executableName,
            isRegularActivationPolicy: handle.isRegularActivationPolicy,
            isTerminated: handle.isTerminated,
            isSameUser: handle.isSameUser,
            isSystemProcess: handle.isSystemProcess,
            isSystemApplication: handle.isSystemApplication,
            startTimeTicks: handle.startTimeTicks
        )
    }

    private static func matchesMetadata(
        _ handle: any ForceQuitApplicationHandle,
        _ target: ForceQuitTarget
    ) -> Bool {
        handle.bundleIdentifier == target.bundleIdentifier
            && handle.executableName == target.executableName
    }

    private var timeoutText: String {
        let parts = timeout.components
        let seconds = Double(parts.seconds) + Double(parts.attoseconds) / 1e18
        return seconds.formatted(.number.precision(.fractionLength(0...1))) + " seconds"
    }
}
