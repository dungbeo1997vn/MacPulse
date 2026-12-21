import SwiftUI

/// Bảng màu dark-first, có bản light tương ứng theo appearance của hệ thống.
/// Mọi thành phần đọc màu từ đây thay vì hard-code trong từng view.
struct OverviewPalette {
    let scheme: ColorScheme

    private var isDark: Bool {
        scheme == .dark
    }

    var canvas: Color {
        isDark
            ? Color(red: 0.047, green: 0.055, blue: 0.071)
            : Color(red: 0.953, green: 0.957, blue: 0.965)
    }

    var sidebar: Color {
        isDark
            ? Color(red: 0.031, green: 0.039, blue: 0.051)
            : Color(red: 0.914, green: 0.922, blue: 0.937)
    }

    var card: Color {
        isDark
            ? Color(red: 0.078, green: 0.09, blue: 0.11)
            : Color.white
    }

    var cardMuted: Color {
        isDark
            ? Color(red: 0.106, green: 0.122, blue: 0.149)
            : Color(red: 0.953, green: 0.957, blue: 0.969)
    }

    var border: Color {
        isDark ? Color.white.opacity(0.07) : Color.black.opacity(0.08)
    }

    var textPrimary: Color {
        isDark
            ? Color(red: 0.937, green: 0.953, blue: 0.965)
            : Color(red: 0.075, green: 0.102, blue: 0.141)
    }

    var textSecondary: Color {
        isDark
            ? Color(red: 0.612, green: 0.663, blue: 0.722)
            : Color(red: 0.333, green: 0.384, blue: 0.443)
    }

    var textTertiary: Color {
        isDark
            ? Color(red: 0.427, green: 0.478, blue: 0.545)
            : Color(red: 0.478, green: 0.529, blue: 0.588)
    }

    var accent: Color {
        isDark
            ? Color(red: 0.306, green: 0.835, blue: 0.757)
            : Color(red: 0.039, green: 0.541, blue: 0.482)
    }

    var accentSoft: Color {
        accent.opacity(isDark ? 0.16 : 0.11)
    }

    var warning: Color {
        isDark
            ? Color(red: 0.965, green: 0.706, blue: 0.333)
            : Color(red: 0.706, green: 0.416, blue: 0.039)
    }

    var live: Color {
        isDark
            ? Color(red: 0.365, green: 0.82, blue: 0.545)
            : Color(red: 0.086, green: 0.588, blue: 0.337)
    }

    var selectionFill: Color {
        accent.opacity(isDark ? 0.18 : 0.12)
    }

    var hoverFill: Color {
        isDark ? Color.white.opacity(0.045) : Color.black.opacity(0.035)
    }

    var iconTile: Color {
        isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.05)
    }

    var markForeground: Color {
        isDark
            ? Color(red: 0.03, green: 0.1, blue: 0.1)
            : Color.white
    }
}
