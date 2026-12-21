import Foundation
import UserNotifications

/// Thông báo macOS cho đợt nghiêm trọng. Chỉ gửi khi người dùng bật trong Settings;
/// không có đường gọi nào khác. Lỗi quyền/đăng ký được nuốt và chỉ ảnh hưởng thông báo.
@MainActor
final class AlertNotifier {
    static let shared = AlertNotifier()

    private init() {}

    /// Xin quyền thông báo. Chỉ gọi khi người dùng chủ động bật tuỳ chọn.
    func requestAuthorization() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    func post(_ event: AlertEvent) {
        let content = UNMutableNotificationContent()
        content.title = event.kind == .cpuHigh ? "CPU load is high" : "Memory pressure is critical"
        content.body = event.summary
        content.interruptionLevel = .timeSensitive

        let request = UNNotificationRequest(
            identifier: "macpulse.alert.\(event.id.uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
