import CoreText
import SwiftUI
import UIKit

/// The typefaces a theme can choose. Four use iOS's system designs; four are
/// OFL fonts bundled inside the app (no downloads, no network). Each bundled
/// family ships Regular / Medium / SemiBold / Bold so Dynamic Type and every
/// SwiftUI weight resolve to a real face.
enum ThemeFontChoice: String, CaseIterable, Codable, Identifiable, Hashable {
    case system
    case rounded
    case serif
    case mono
    case lora
    case playfair
    case dmSans
    case caveat

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .rounded: return "Rounded"
        case .serif: return "Serif"
        case .mono: return "Mono"
        case .lora: return "Lora"
        case .playfair: return "Playfair"
        case .dmSans: return "DM Sans"
        case .caveat: return "Caveat"
        }
    }

    var isBundled: Bool {
        switch self {
        case .lora, .playfair, .dmSans, .caveat: return true
        default: return false
        }
    }

    /// Resolves a SwiftUI text style + weight in this typeface. Bundled
    /// fonts scale with Dynamic Type via `relativeTo:`.
    func font(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        switch self {
        case .system:
            return Font.system(style, design: .default).weight(weight)
        case .rounded:
            return Font.system(style, design: .rounded).weight(weight)
        case .serif:
            return Font.system(style, design: .serif).weight(weight)
        case .mono:
            return Font.system(style, design: .monospaced).weight(weight)
        case .lora, .playfair, .dmSans, .caveat:
            ThemeFontRegistry.registerIfNeeded()
            return Font.custom(
                postScriptName(for: weight),
                size: Self.pointSize(for: style),
                relativeTo: style
            )
        }
    }

    private func postScriptName(for weight: Font.Weight) -> String {
        let suffix: String
        if weight == .bold || weight == .heavy || weight == .black {
            suffix = "Bold"
        } else if weight == .semibold {
            suffix = "SemiBold"
        } else if weight == .medium {
            suffix = "Medium"
        } else {
            suffix = "Regular"
        }
        switch self {
        case .lora: return "Lora-\(suffix)"
        case .playfair: return "PlayfairDisplay-\(suffix)"
        case .dmSans: return "DMSans9pt-\(suffix)"
        case .caveat: return "Caveat-\(suffix)"
        default: return "Lora-\(suffix)"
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
        "Lora-Regular", "Lora-Medium", "Lora-SemiBold", "Lora-Bold",
        "PlayfairDisplay-Regular", "PlayfairDisplay-Medium", "PlayfairDisplay-SemiBold", "PlayfairDisplay-Bold",
        "DMSans-Regular", "DMSans-Medium", "DMSans-SemiBold", "DMSans-Bold",
        "Caveat-Regular", "Caveat-Medium", "Caveat-SemiBold", "Caveat-Bold",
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

/// Resolved font for the active theme. Every readable label in the app uses
/// this modifier so a theme's typeface follows through everywhere.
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
