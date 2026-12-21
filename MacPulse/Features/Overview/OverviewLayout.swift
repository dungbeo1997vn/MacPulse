import CoreGraphics

/// Hai cách trình bày Overview theo bề rộng cửa sổ.
///
/// 680 px là mốc thiết kế của bản compact, không phải minimum width.
/// Minimum width thực tế thấp hơn (560 px) và vẫn dùng bản compact.
enum OverviewLayoutMode: Equatable, Sendable {
    case wide
    case compact

    static let wideBreakpoint: CGFloat = 920
    static let defaultWindowWidth: CGFloat = 680
    static let defaultWindowHeight: CGFloat = 704
    static let minimumWindowWidth: CGFloat = 560
    static let minimumWindowHeight: CGFloat = 560

    init(width: CGFloat) {
        self = width >= Self.wideBreakpoint ? .wide : .compact
    }

    var isCompact: Bool {
        self == .compact
    }

    var sidebarWidth: CGFloat {
        self == .wide ? 216 : 0
    }

    var cpuColumnWidth: CGFloat {
        self == .wide ? 112 : 78
    }

    var footprintColumnWidth: CGFloat {
        self == .wide ? 150 : 106
    }

    /// Đệm ngoài của danh sách cuộn bên trong thẻ.
    var listOuterPadding: CGFloat {
        self == .wide ? 8 : 6
    }

    /// Đệm trong của mỗi dòng; cộng với `listOuterPadding` thành lề cột.
    var listRowHorizontalPadding: CGFloat {
        self == .wide ? 12 : 8
    }

    /// Lề ngang của hàng tiêu đề cột, khớp tổng lề của dòng.
    var listHeaderHorizontalPadding: CGFloat {
        listOuterPadding + listRowHorizontalPadding
    }

    var rowHeight: CGFloat {
        self == .wide ? 54 : 46
    }

    var iconSize: CGFloat {
        self == .wide ? 32 : 26
    }

    var tableColumnSpacing: CGFloat {
        self == .wide ? 12 : 8
    }
}
