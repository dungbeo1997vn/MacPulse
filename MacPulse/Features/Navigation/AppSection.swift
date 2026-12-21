import Foundation

/// Các màn đã có trong app (thứ tự theo Penpot). History/saved sessions chưa có màn riêng.
enum AppSection: String, CaseIterable, Identifiable, Sendable {
    case overview
    case workloads
    case alerts
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .workloads: return "Workloads"
        case .alerts: return "Alerts"
        case .settings: return "Settings"
        }
    }

    var symbolName: String {
        switch self {
        case .overview: return "rectangle.3.group"
        case .workloads: return "square.stack.3d.up"
        case .alerts: return "bell"
        case .settings: return "gearshape"
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .overview:
            return "Overview"
        case .workloads:
            return "Developer Workloads"
        case .alerts:
            return "Alerts"
        case .settings:
            return "Settings"
        }
    }
}
