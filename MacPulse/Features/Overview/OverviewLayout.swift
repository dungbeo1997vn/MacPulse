import CoreGraphics

/// Bốn cách trình bày Overview theo bề rộng cửa sổ, khớp các board Penpot:
/// - `wide`: Overview 1240 × 820
/// - `compact`: compact 680 × 704
/// - `small`: Overview · Small screen 380 × 560
/// - `ultraSmall`: Overview · Ultra-small 280 × 256
enum OverviewLayoutMode: Equatable, Sendable {
    case wide
    case compact
    case small
    case ultraSmall

    static let wideBreakpoint: CGFloat = 920
    static let compactBreakpoint: CGFloat = 560
    static let smallBreakpoint: CGFloat = 340

    static let defaultWindowWidth: CGFloat = 680
    static let defaultWindowHeight: CGFloat = 704
    static let minimumWindowWidth: CGFloat = 280
    static let minimumWindowHeight: CGFloat = 256

    init(width: CGFloat) {
        if width >= Self.wideBreakpoint {
            self = .wide
        } else if width >= Self.compactBreakpoint {
            self = .compact
        } else if width >= Self.smallBreakpoint {
            self = .small
        } else {
            self = .ultraSmall
        }
    }

    var isWide: Bool { self == .wide }
    var isCompact: Bool { self == .compact }
    var isSmall: Bool { self == .small }
    var isUltraSmall: Bool { self == .ultraSmall }
    var showsNavigation: Bool { self == .wide || self == .compact }

    var sidebarWidth: CGFloat {
        isWide ? 210 : 0
    }

    var cpuColumnWidth: CGFloat {
        isWide ? 112 : 78
    }

    var footprintColumnWidth: CGFloat {
        isWide ? 150 : 106
    }

    /// Đệm ngoài của danh sách cuộn bên trong thẻ.
    var listOuterPadding: CGFloat {
        isWide ? 8 : 6
    }

    /// Đệm trong của mỗi dòng; cộng với `listOuterPadding` thành lề cột.
    var listRowHorizontalPadding: CGFloat {
        isWide ? 12 : 8
    }

    /// Lề ngang của hàng tiêu đề cột, khớp tổng lề của dòng.
    var listHeaderHorizontalPadding: CGFloat {
        listOuterPadding + listRowHorizontalPadding
    }

    var rowHeight: CGFloat {
        isWide ? 54 : 46
    }

    var iconSize: CGFloat {
        isWide ? 32 : 26
    }

    var tableColumnSpacing: CGFloat {
        isWide ? 12 : 8
    }
}
