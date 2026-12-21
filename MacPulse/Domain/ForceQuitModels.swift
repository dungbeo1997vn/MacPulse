import Foundation

/// Ứng dụng GUI mà người dùng có thể chọn Force Quit từ menu của dòng app.
/// Chỉ chứa thông tin đã hiển thị trên Overview; không chứa đường dẫn hay dữ liệu tiến trình.
struct ForceQuitTarget: Sendable, Equatable, Identifiable {
    let instanceID: AppInstanceID
    let pid: Int32
    let name: String
    let bundleIdentifier: String?
    let executableName: String?

    var id: AppInstanceID { instanceID }

    init(
        instanceID: AppInstanceID,
        pid: Int32,
        name: String,
        bundleIdentifier: String?,
        executableName: String?
    ) {
        self.instanceID = instanceID
        self.pid = pid
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.executableName = executableName
    }

    init(app: AppUsage) {
        self.init(
            instanceID: app.id,
            pid: app.pid,
            name: app.name,
            bundleIdentifier: app.bundleIdentifier,
            executableName: app.executableName
        )
    }
}

/// Lý do từ chối thao tác Force Quit. Tất cả đều là từ chối an toàn, không gọi hệ thống.
enum ForceQuitDenialReason: String, Sendable, Equatable {
    case terminated
    case systemProcess
    case currentApplication
    case notGUIApplication
    case otherUser
    case systemApplication
    case missingIdentity

    var message: String {
        switch self {
        case .terminated:
            return "The application exited before the action."
        case .systemProcess:
            return "Cannot force quit a system process."
        case .currentApplication:
            return "Cannot force quit MacPulse."
        case .notGUIApplication:
            return "Only regular GUI applications are eligible."
        case .otherUser:
            return "The process belongs to another user."
        case .systemApplication:
            return "System applications are not eligible."
        case .missingIdentity:
            return "Could not verify the process identity."
        }
    }
}

enum ForceQuitEligibility: Sendable, Equatable {
    case allowed
    case denied(ForceQuitDenialReason)

    var isAllowed: Bool {
        if case .allowed = self { return true }
        return false
    }
}

/// Dữ liệu để quyết định một app GUI có được phép Force Quit không.
/// Tách khỏi AppKit để test được mọi nhánh từ chối mà không đụng app đang chạy.
struct ForceQuitCandidate: Sendable, Equatable {
    let pid: Int32
    let bundleIdentifier: String?
    let executableName: String?
    let isRegularActivationPolicy: Bool
    let isTerminated: Bool
    let isSameUser: Bool
    let isSystemProcess: Bool
    /// App nằm trong `/System` (ví dụ Finder, Dock) — không thao tác.
    let isSystemApplication: Bool
    let startTimeTicks: UInt64?
}

enum ForceQuitPolicy {
    static func eligibility(
        _ candidate: ForceQuitCandidate,
        currentPID: Int32,
        currentBundleIdentifier: String?
    ) -> ForceQuitEligibility {
        if candidate.isTerminated { return .denied(.terminated) }
        if candidate.pid <= 1 || candidate.isSystemProcess { return .denied(.systemProcess) }
        if candidate.pid == currentPID {
            return .denied(.currentApplication)
        }
        if let currentBundleIdentifier, !currentBundleIdentifier.isEmpty,
           candidate.bundleIdentifier == currentBundleIdentifier {
            return .denied(.currentApplication)
        }
        if !candidate.isRegularActivationPolicy { return .denied(.notGUIApplication) }
        if !candidate.isSameUser { return .denied(.otherUser) }
        if candidate.isSystemApplication { return .denied(.systemApplication) }
        guard candidate.startTimeTicks != nil else { return .denied(.missingIdentity) }
        return .allowed
    }
}

/// Kết quả thực tế sau khi xác nhận Force Quit. UI hiển thị thông báo tương ứng.
enum ForceQuitOutcome: Sendable, Equatable {
    case terminated
    case alreadyExited
    case identityMismatch
    case refused(String)

    var title: String {
        switch self {
        case .terminated: return "Force Quit Complete"
        case .alreadyExited: return "Application Exited"
        case .identityMismatch: return "Action Not Performed"
        case .refused: return "Force Quit Failed"
        }
    }

    func message(for target: ForceQuitTarget) -> String {
        switch self {
        case .terminated:
            return "\(target.name) was force quit."
        case .alreadyExited:
            return "\(target.name) exited before the action was sent."
        case .identityMismatch:
            return "\(target.name) changed or no longer matches its original identity. No command was sent."
        case .refused(let reason):
            return reason
        }
    }
}
