import SwiftUI

/// Design tokens lấy từ Penpot `MacPulse · UI Review` (dark-first).
/// Mọi thành phần đọc màu từ đây thay vì hard-code trong từng view.
struct OverviewPalette {
    let scheme: ColorScheme

    private var isDark: Bool {
        scheme == .dark
    }

    /// Nền cửa sổ chính: #10141C (dark).
    var canvas: Color {
        isDark ? Self.darkCanvas : Self.lightCanvas
    }

    /// Nền sidebar/title bar: #151A25 (dark).
    var sidebar: Color {
        isDark ? Self.darkSidebar : Self.lightSidebar
    }

    /// Nền card: #1A2130 (dark).
    var card: Color {
        isDark ? Self.darkCard : Self.lightCard
    }

    /// Nền hàng/bảng inset bên trong card: #111722 (dark).
    var cardMuted: Color {
        isDark ? Self.darkInset : Self.lightInset
    }

    /// Viền card/divider: #2C3749 (dark).
    var border: Color {
        isDark ? Self.darkBorder : Self.lightBorder
    }

    /// Chữ chính: #F1F5FB (dark).
    var textPrimary: Color {
        isDark ? Self.darkTextPrimary : Self.lightTextPrimary
    }

    /// Chữ phụ: #ADBACB (dark).
    var textSecondary: Color {
        isDark ? Self.darkTextSecondary : Self.lightTextSecondary
    }

    /// Chữ mờ hơn cho metadata/caption.
    var textTertiary: Color {
        isDark ? Self.darkTextTertiary : Self.lightTextTertiary
    }

    /// Nhấn chính: #90B8FF (dark).
    var accent: Color {
        isDark ? Self.darkAccent : Self.lightAccent
    }

    /// Nền pill/mục đang chọn: #253B58 (dark).
    var accentSoft: Color {
        isDark ? Self.darkAccentSoft : Self.lightAccentSoft
    }

    /// Cảnh báo/nhấn phụ: #F6CE88 (dark).
    var warning: Color {
        isDark ? Self.darkWarning : Self.lightWarning
    }

    /// Trạng thái tốt: #78E0BA (dark).
    var live: Color {
        isDark ? Self.darkLive : Self.lightLive
    }

    /// Trạng thái nghiêm trọng: #FF625B (dark).
    var critical: Color {
        isDark ? Self.darkCritical : Self.lightCritical
    }

    /// Trạng thái chú ý nhẹ: #FFC04A (dark).
    var caution: Color {
        isDark ? Self.darkCaution : Self.lightCaution
    }

    var selectionFill: Color {
        accentSoft
    }

    var hoverFill: Color {
        isDark ? Color.white.opacity(0.045) : Color.black.opacity(0.035)
    }

    var iconTile: Color {
        isDark ? Self.darkIconTile : Self.lightIconTile
    }

    var markForeground: Color {
        isDark ? Self.darkMarkForeground : Self.lightMarkForeground
    }

    // MARK: - Dark tokens (Penpot)

    private static let darkCanvas = Color(hex: 0x10141C)
    private static let darkSidebar = Color(hex: 0x151A25)
    private static let darkCard = Color(hex: 0x1A2130)
    private static let darkInset = Color(hex: 0x111722)
    private static let darkBorder = Color(hex: 0x2C3749)
    private static let darkTextPrimary = Color(hex: 0xF1F5FB)
    private static let darkTextSecondary = Color(hex: 0xADBACB)
    private static let darkTextTertiary = Color(hex: 0x7F8DA3)
    private static let darkAccent = Color(hex: 0x90B8FF)
    private static let darkAccentSoft = Color(hex: 0x253B58)
    private static let darkWarning = Color(hex: 0xF6CE88)
    private static let darkLive = Color(hex: 0x78E0BA)
    private static let darkCritical = Color(hex: 0xFF625B)
    private static let darkCaution = Color(hex: 0xFFC04A)
    private static let darkIconTile = Color(hex: 0x253B58)
    private static let darkMarkForeground = Color(hex: 0x10141C)

    // MARK: - Light tokens (derived, cùng ngữ nghĩa)

    private static let lightCanvas = Color(hex: 0xF3F6FB)
    private static let lightSidebar = Color(hex: 0xE8EEF8)
    private static let lightCard = Color(hex: 0xFFFFFF)
    private static let lightInset = Color(hex: 0xF1F5FB)
    private static let lightBorder = Color(hex: 0xD4DDEB)
    private static let lightTextPrimary = Color(hex: 0x10141C)
    private static let lightTextSecondary = Color(hex: 0x4A5A70)
    private static let lightTextTertiary = Color(hex: 0x6F7F96)
    private static let lightAccent = Color(hex: 0x2D63C7)
    private static let lightAccentSoft = Color(hex: 0xD9E6FB)
    private static let lightWarning = Color(hex: 0x9A5F06)
    private static let lightLive = Color(hex: 0x147A5A)
    private static let lightCritical = Color(hex: 0xC0362E)
    private static let lightCaution = Color(hex: 0xA96B00)
    private static let lightIconTile = Color(hex: 0xE3ECFA)
    private static let lightMarkForeground = Color.white
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
