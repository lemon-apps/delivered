import Foundation
import SwiftUI

/// A named look for Delivered: a typeface, a sent-bubble colour and a
/// background (the standard backdrop, a live look, a custom colour or a
/// photo). Themes apply across the whole app and live only on this iPhone.
struct AppTheme: Codable, Equatable, Hashable, Identifiable {
    var id: String
    var name: String
    var fontID: String
    var bubbleID: String
    var background: ThreadBackground?

    init(
        id: String = UUID().uuidString,
        name: String,
        fontID: String = ThemeFontChoice.system.rawValue,
        bubbleID: String = BubbleColorChoice.defaultID,
        background: ThreadBackground? = nil
    ) {
        self.id = id
        self.name = name
        self.fontID = fontID
        self.bubbleID = bubbleID
        self.background = background
    }

    var fontChoice: ThemeFontChoice {
        ThemeFontChoice(rawValue: fontID) ?? .system
    }

    var bubbleChoice: BubbleColorChoice {
        BubbleColorChoice.option(for: bubbleID)
    }

    var isBuiltIn: Bool {
        id.hasPrefix(BuiltInThemes.idPrefix)
    }

    /// Trimmed, validated copy ready to save.
    func normalized() -> AppTheme {
        var copy = self
        if copy.id.isEmpty || copy.isBuiltIn {
            copy.id = UUID().uuidString
        }
        let trimmed = copy.name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.name = trimmed.isEmpty ? "My Theme" : String(trimmed.prefix(28))
        copy.fontID = copy.fontChoice.rawValue
        copy.bubbleID = copy.bubbleChoice.id
        return copy
    }

    /// A short phrase for VoiceOver and previews.
    var summary: String {
        "\(fontChoice.title) font, \(bubbleChoice.name.lowercased()) bubbles, \(backgroundSummary)"
    }

    var backgroundSummary: String {
        guard let background else { return "Default background" }
        switch background.kind {
        case .color:
            return "Custom color background"
        case .motion:
            return "\(background.effect?.title ?? "Live") background"
        case .photo:
            return "Photo background"
        }
    }
}

// MARK: - Built-in themes

enum BuiltInThemes {
    static let idPrefix = "builtin."

    static let defaultTheme = AppTheme(
        id: "builtin.glass",
        name: "Glass",
        fontID: ThemeFontChoice.system.rawValue,
        bubbleID: "blue",
        background: nil
    )

    /// Presets made for Delivered. Every one can be used as-is, or copied
    /// with + and reshaped into a custom theme.
    static let all: [AppTheme] = [
        defaultTheme,
        AppTheme(
            id: "builtin.snowfall",
            name: "Snowfall",
            fontID: ThemeFontChoice.rounded.rawValue,
            bubbleID: "indigo",
            background: .motion(.snowfall)
        ),
        AppTheme(
            id: "builtin.midnight",
            name: "Midnight",
            fontID: ThemeFontChoice.playfair.rawValue,
            bubbleID: "violet",
            background: .motion(.starfield)
        ),
        AppTheme(
            id: "builtin.aurora",
            name: "Aurora",
            fontID: ThemeFontChoice.dmSans.rawValue,
            bubbleID: "teal",
            background: .motion(.aurora)
        ),
        AppTheme(
            id: "builtin.rain",
            name: "Rain",
            fontID: ThemeFontChoice.serif.rawValue,
            bubbleID: "slate",
            background: .motion(.rain)
        ),
        AppTheme(
            id: "builtin.linen",
            name: "Linen",
            fontID: ThemeFontChoice.lora.rawValue,
            bubbleID: "amber",
            background: .color(hue: 0.09, gradient: 0.62, tone: 0.28)
        ),
        AppTheme(
            id: "builtin.blush",
            name: "Blush",
            fontID: ThemeFontChoice.caveat.rawValue,
            bubbleID: "rose",
            background: .color(hue: 0.96, gradient: 0.55, tone: 0.30)
        ),
        AppTheme(
            id: "builtin.sunset",
            name: "Sunset",
            fontID: ThemeFontChoice.dmSans.rawValue,
            bubbleID: "coral",
            background: .color(hue: 0.045, gradient: 0.78, tone: 0.52)
        ),
        AppTheme(
            id: "builtin.graphite",
            name: "Graphite",
            fontID: ThemeFontChoice.mono.rawValue,
            bubbleID: "slate",
            background: .color(hue: 0.60, gradient: 0.18, tone: 0.82)
        ),
    ]

    static func theme(id: String) -> AppTheme? {
        all.first(where: { $0.id == id })
    }
}

// MARK: - Environment

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue = BuiltInThemes.defaultTheme
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}
