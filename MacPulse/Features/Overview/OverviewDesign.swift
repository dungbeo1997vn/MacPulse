import CoreText
import Foundation
import SwiftUI

/// Typography theo Penpot `MacPulse · UI Review`: Inter, fallback sang system
/// font nếu font bundled không đăng ký được.
enum OverviewDesign {
    static let fontIsAvailable: Bool = {
        guard let url = Bundle.main.url(forResource: "InterVariable", withExtension: "ttf")
            ?? Bundle.main.url(forResource: "InterVariable", withExtension: "ttf", subdirectory: "Resources")
        else {
            return false
        }
        var error: Unmanaged<CFError>?
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
    }()

    static func postScriptName(for weight: Font.Weight) -> String {
        switch weight {
        case .ultraLight: return "InterVariable-Thin"
        case .thin: return "InterVariable-Thin"
        case .light: return "InterVariable-Light"
        case .regular: return "InterVariable"
        case .medium: return "InterVariable-Medium"
        case .semibold: return "InterVariable-SemiBold"
        case .bold: return "InterVariable-Bold"
        case .heavy: return "InterVariable-ExtraBold"
        case .black: return "InterVariable-Black"
        default: return "InterVariable"
        }
    }
}

extension Font {
    /// Inter theo design Penpot; `design` chỉ dùng cho fallback system font.
    static func macPulse(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default
    ) -> Font {
        if OverviewDesign.fontIsAvailable {
            return .custom(OverviewDesign.postScriptName(for: weight), size: size)
        }
        return .system(size: size, weight: weight, design: design)
    }
}
