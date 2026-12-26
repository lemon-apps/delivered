import CoreText
import SwiftUI
import UIKit

/// The typefaces the Ditto-inspired conversation themes use. All are OFL
/// fonts bundled inside the app (no downloads, no network), registered at
/// runtime with CoreText and scaled with Dynamic Type. Glass uses the system
/// font.
enum ThemeFontChoice: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case system
    case inter
    case comfortaa
    case cherryBombOne
    case silkscreen
    case nunito
    case courierPrime
    case dmSans
    case merriweather
    case lora

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .inter: return "Inter"
        case .comfortaa: return "Comfortaa"
        case .cherryBombOne: return "Cherry Bomb One"
        case .silkscreen: return "Silkscreen"
        case .nunito: return "Nunito"
        case .courierPrime: return "Courier Prime"
        case .dmSans: return "DM Sans"
        case .merriweather: return "Merriweather"
        case .lora: return "Lora"
        }
    }

    var isBundled: Bool { self != .system }

    /// Resolves a SwiftUI text style + weight in this typeface. Bundled
    /// fonts scale with Dynamic Type via `relativeTo:`.
    func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        switch self {
        case .system:
            return Font.system(style, design: .default).weight(weight)
        default:
            ThemeFontRegistry.registerIfNeeded()
            return Font.custom(
                postScriptName(for: weight),
                size: Self.pointSize(for: style),
                relativeTo: style
            )
        }
    }

    private func postScriptName(for weight: Font.Weight) -> String {
        let heavy = weight == .bold || weight == .heavy || weight == .black
        let medium = weight == .medium
        let semibold = weight == .semibold
        switch self {
        case .system:
            return ""
        case .inter:
            if heavy { return "Inter-Bold" }
            if semibold { return "Inter-SemiBold" }
            if medium { return "Inter-Medium" }
            return "Inter-Regular"
        case .comfortaa:
            if heavy { return "Comfortaa-Bold" }
            if semibold { return "Comfortaa-SemiBold" }
            if medium { return "Comfortaa-Medium" }
            return "Comfortaa-Regular"
        case .cherryBombOne:
            return "CherryBombOne-Regular"
        case .silkscreen:
            return (heavy || semibold || medium) ? "Silkscreen-Bold" : "Silkscreen-Regular"
        case .nunito:
            if heavy { return "Nunito-Bold" }
            if semibold { return "Nunito-SemiBold" }
            if medium { return "Nunito-Medium" }
            return "Nunito-Regular"
        case .courierPrime:
            return (heavy || semibold || medium) ? "CourierPrime-Bold" : "CourierPrime-Regular"
        case .dmSans:
            if heavy { return "DMSans9pt-Bold" }
            if semibold { return "DMSans9pt-SemiBold" }
            if medium { return "DMSans9pt-Medium" }
            return "DMSans9pt-Regular"
        case .merriweather:
            if heavy { return "Merriweather-Bold" }
            if semibold { return "Merriweather-SemiBold" }
            if medium { return "Merriweather-Medium" }
            return "Merriweather-Regular"
        case .lora:
            if heavy { return "Lora-Bold" }
            if semibold { return "Lora-SemiBold" }
            if medium { return "Lora-Medium" }
            return "Lora-Regular"
        }
    }

    private static func pointSize(for style: Font.TextStyle) -> CGFloat {
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline: return 17
        case .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        @unknown default: return 17
        }
    }
}

/// Registers the bundled font files for the lifetime of the app.
enum ThemeFontRegistry {
    private final class State: @unchecked Sendable {
        private let lock = NSLock()
        private var registered = false

        func once(_ work: () -> Void) {
            lock.lock()
            defer { lock.unlock() }
            guard !registered else { return }
            registered = true
            work()
        }
    }

    private static let state = State()

    private static let files = [
        "Inter-Regular", "Inter-Medium", "Inter-SemiBold", "Inter-Bold",
        "Comfortaa-Regular", "Comfortaa-Medium", "Comfortaa-SemiBold", "Comfortaa-Bold",
        "CherryBombOne-Regular",
        "Silkscreen-Regular", "Silkscreen-Bold",
        "Nunito-Regular", "Nunito-Medium", "Nunito-SemiBold", "Nunito-Bold",
        "CourierPrime-Regular", "CourierPrime-Bold",
        "DMSans-Regular", "DMSans-Medium", "DMSans-SemiBold", "DMSans-Bold",
        "Merriweather-Regular", "Merriweather-Medium", "Merriweather-SemiBold", "Merriweather-Bold",
        "Lora-Regular", "Lora-Medium", "Lora-SemiBold", "Lora-Bold",
    ]

    static func registerIfNeeded() {
        state.once {
            for name in files {
                guard let url = Bundle.module.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts")
                    ?? Bundle.module.url(forResource: name, withExtension: "ttf") else { continue }
                var error: Unmanaged<CFError>?
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
            }
        }
    }
}

/// Resolved font for the current conversation theme. Readable labels use this
/// modifier so a theme's typeface follows through the conversation.
private struct ThemeFontModifier: ViewModifier {
    @Environment(\.appTheme) private var theme

    let style: Font.TextStyle
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(theme.fontChoice.font(style, weight: weight))
    }
}

extension View {
    func themeFont(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> some View {
        modifier(ThemeFontModifier(style: style, weight: weight))
    }
}
