import SwiftUI
import UIKit

/// An HSL colour, the way Ditto's themes define their three core colours.
/// Keeping the HSL source lets us derive readable secondary text and tints
/// the same way Ditto does.
struct HSLColor: Hashable, Sendable, Codable {
    var h: Double
    var s: Double
    var l: Double

    private var rgb: (r: Double, g: Double, b: Double) {
        let hue = ((h.truncatingRemainder(dividingBy: 360)) + 360)
            .truncatingRemainder(dividingBy: 360)
        let sat = min(max(s, 0), 100) / 100
        let light = min(max(l, 0), 100) / 100
        let a = sat * min(light, 1 - light)
        func channel(_ n: Double) -> Double {
            let k = (n + hue / 30).truncatingRemainder(dividingBy: 12)
            return light - a * max(-1, min(k - 3, min(9 - k, 1)))
        }
        return (channel(0), channel(8), channel(4))
    }

    var uiColor: UIColor {
        let c = rgb
        return UIColor(red: c.r, green: c.g, blue: c.b, alpha: 1)
    }

    var color: Color { Color(uiColor: uiColor) }

    /// WCAG relative luminance, used for contrast and dark/light detection.
    var luminance: Double {
        let c = rgb
        func linear(_ value: Double) -> Double {
            value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    init(h: Double, s: Double, l: Double) {
        self.h = h
        self.s = s
        self.l = l
    }

    /// Builds HSL from a picked display colour (components 0...1).
    init(red: Double, green: Double, blue: Double) {
        let r = min(max(red, 0), 1)
        let g = min(max(green, 0), 1)
        let b = min(max(blue, 0), 1)
        let maxValue = max(r, g, b)
        let minValue = min(r, g, b)
        let delta = maxValue - minValue
        let lightness = (maxValue + minValue) / 2
        var hue = 0.0
        var saturation = 0.0
        if delta > 0.0001 {
            saturation = lightness > 0.5
                ? delta / (2 - maxValue - minValue)
                : delta / (maxValue + minValue)
            switch maxValue {
            case r:
                hue = (g - b) / delta + (g < b ? 6 : 0)
            case g:
                hue = (b - r) / delta + 2
            default:
                hue = (r - g) / delta + 4
            }
            hue *= 60
        }
        self.init(h: hue, s: saturation * 100, l: lightness * 100)
    }

    func lightened(_ amount: Double) -> HSLColor {
        HSLColor(h: h, s: s, l: min(100, l + amount))
    }

    func darkened(_ amount: Double) -> HSLColor {
        HSLColor(h: h, s: s, l: max(0, l - amount))
    }
}

/// The three colours every Ditto-style theme is built from.
struct ThemeCore: Hashable, Sendable, Codable {
    var background: HSLColor
    var text: HSLColor
    var primary: HSLColor

    /// Ditto's derived muted foreground: a dimmer, calmer version of text.
    func mutedText(dark: Bool) -> HSLColor {
        if dark {
            return HSLColor(
                h: text.h,
                s: max(text.s - 20, 0),
                l: max(text.l - 30, 40)
            )
        }
        return HSLColor(
            h: text.h,
            s: max(text.s - 30, 0),
            l: min(text.l + 35, 55)
        )
    }

    /// Ditto's contrast picker: near-black navy on light primaries, white on
    /// dark ones, split at 0.5 perceptual luminance.
    var primaryForeground: HSLColor {
        primary.luminance > 0.5
            ? HSLColor(h: 222.2, s: 84, l: 4.9)
            : HSLColor(h: 0, s: 0, l: 100)
    }
}

/// A conversation's look, ported from Ditto's built-in themes: three core
/// colours (background, text, primary/bubble), a typeface, and a bundled
/// wallpaper. Glass is Delivered's default iOS-glass look and uses no override.
/// Themes are chosen per conversation in Edit Person.
struct AppTheme: Identifiable, Hashable, Sendable, Codable {
    var id: String
    var name: String
    var emoji: String
    var fontChoice: ThemeFontChoice
    /// nil only for Glass, which keeps the app's original dynamic look.
    var core: ThemeCore?
    /// A bundled wallpaper name from `ThemeImages`.
    var backgroundImageName: String?
    /// How much the background colour softens the wallpaper.
    var scrimOpacity: Double
    /// A photo wallpaper stored in `ThemeWallpaperFiles`, used by custom themes.
    var backgroundPhotoFileName: String? = nil

    var isGlass: Bool { core == nil }
    var isCustom: Bool { id.hasPrefix(Self.customPrefix) }
    var isDark: Bool { (core?.background.luminance ?? 1) < 0.2 }

    // MARK: Colours

    var backgroundColor: Color { core?.background.color ?? .clear }
    var textColor: Color { core?.text.color ?? .primary }
    var mutedTextColor: Color {
        guard let core else { return .secondary }
        return core.mutedText(dark: isDark).color
    }
    var accentColor: Color { core?.primary.color ?? Palette.bubble }
    /// A lighter primary for dark surfaces and avatar initials.
    var accentLightColor: Color {
        (core?.primary.lightened(22).color) ?? Palette.bubbleLight
    }
    /// A deeper primary for light surfaces and shadows.
    var accentDeepColor: Color {
        (core?.primary.darkened(8).color) ?? Palette.bubbleDeep
    }
    /// Text drawn on top of a primary-filled bubble or button.
    var bubbleForegroundColor: Color {
        core?.primaryForeground.color ?? .white
    }
    var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accentLightColor, accentColor, accentDeepColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
    /// Glass keeps the original blue gradient; Ditto themes stay true to their
    /// primary colour with just a whisper of depth.
    var bubbleGradient: LinearGradient {
        if let core {
            return LinearGradient(
                colors: [
                    core.primary.lightened(4).color,
                    core.primary.color,
                    core.primary.darkened(5).color,
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return Palette.bubbleGradient
    }

    /// Fixed light/dark appearance for Ditto themes; nil (follow the system)
    /// for Glass.
    var preferredColorScheme: ColorScheme? {
        guard !isGlass else { return nil }
        return isDark ? .dark : .light
    }

    /// The wallpaper for the full-bleed conversation backdrop, if any.
    @MainActor
    var backgroundImage: UIImage? {
        if let photo = backgroundPhotoFileName {
            return ThemeWallpaperFiles.image(named: photo)
        }
        return ThemeImages.image(named: backgroundImageName)
    }

    var summary: String {
        guard !isGlass else { return "System font, blue bubbles, default backdrop" }
        let origin = isCustom ? "custom" : "Ditto"
        return "\(fontChoice.title) font, \(isDark ? "dark" : "light") background, \(origin)"
    }

    var accessibilitySummary: String {
        guard !isGlass else { return "iOS glass look" }
        return "\(isCustom ? "Custom theme. " : "")\(fontChoice.title) font, \(isDark ? "dark" : "light") colors"
    }

    // MARK: - Built-in themes

    static let glassID = "glass"
    static let customPrefix = "custom."
    static let glass = AppTheme(
        id: glassID,
        name: "Glass",
        emoji: "🫧",
        fontChoice: .system,
        core: nil,
        backgroundImageName: nil,
        scrimOpacity: 0
    )

    /// Glass first, then Ditto's ported presets.
    static let all: [AppTheme] = [
        glass,
        AppTheme(
            id: "the-quest",
            name: "The Quest",
            emoji: "🗺️",
            fontChoice: .inter,
            core: ThemeCore(
                background: HSLColor(h: 0, s: 0, l: 5.1),
                text: HSLColor(h: 120, s: 28.8, l: 88.4),
                primary: HSLColor(h: 98.3, s: 59.2, l: 19.2)
            ),
            backgroundImageName: "thequest",
            scrimOpacity: 0.22
        ),
        AppTheme(
            id: "mspaint",
            name: "MS Paint",
            emoji: "🖥️",
            fontChoice: .silkscreen,
            core: ThemeCore(
                background: HSLColor(h: 200, s: 20, l: 95),
                text: HSLColor(h: 0, s: 0, l: 10),
                primary: HSLColor(h: 240, s: 100, l: 50)
            ),
            backgroundImageName: "mspaint",
            scrimOpacity: 0.10
        ),
        AppTheme(
            id: "kawaii",
            name: "Kawaii",
            emoji: "🌸",
            fontChoice: .cherryBombOne,
            core: ThemeCore(
                background: HSLColor(h: 340, s: 60, l: 95),
                text: HSLColor(h: 345, s: 30, l: 35),
                primary: HSLColor(h: 340, s: 100, l: 76)
            ),
            backgroundImageName: "kawaii",
            scrimOpacity: 0.16
        ),
        AppTheme(
            id: "pink",
            name: "Pink",
            emoji: "🩷",
            fontChoice: .comfortaa,
            core: ThemeCore(
                background: HSLColor(h: 330, s: 100, l: 96),
                text: HSLColor(h: 330, s: 30, l: 10),
                primary: HSLColor(h: 330, s: 90, l: 60)
            ),
            backgroundImageName: "pink",
            scrimOpacity: 0.12
        ),
        AppTheme(
            id: "sky",
            name: "Sky",
            emoji: "☁️",
            fontChoice: .nunito,
            core: ThemeCore(
                background: HSLColor(h: 200, s: 60, l: 88),
                text: HSLColor(h: 220, s: 30, l: 15),
                primary: HSLColor(h: 280, s: 55, l: 65)
            ),
            backgroundImageName: "sky",
            scrimOpacity: 0.10
        ),
        AppTheme(
            id: "motherboard",
            name: "Motherboard",
            emoji: "🪟",
            fontChoice: .courierPrime,
            core: ThemeCore(
                background: HSLColor(h: 0, s: 0, l: 75),
                text: HSLColor(h: 0, s: 0, l: 5),
                primary: HSLColor(h: 240, s: 100, l: 30)
            ),
            backgroundImageName: "motherboard",
            scrimOpacity: 0.12
        ),
        AppTheme(
            id: "ocean",
            name: "Ocean",
            emoji: "🌊",
            fontChoice: .nunito,
            core: ThemeCore(
                background: HSLColor(h: 195, s: 50, l: 12),
                text: HSLColor(h: 185, s: 30, l: 92),
                primary: HSLColor(h: 175, s: 70, l: 50)
            ),
            backgroundImageName: "ocean",
            scrimOpacity: 0.30
        ),
        AppTheme(
            id: "galaxy",
            name: "Galaxy",
            emoji: "🌌",
            fontChoice: .dmSans,
            core: ThemeCore(
                background: HSLColor(h: 260, s: 40, l: 8),
                text: HSLColor(h: 220, s: 30, l: 95),
                primary: HSLColor(h: 270, s: 80, l: 65)
            ),
            backgroundImageName: "galaxy",
            scrimOpacity: 0.20
        ),
        AppTheme(
            id: "forest",
            name: "Forest",
            emoji: "🌲",
            fontChoice: .merriweather,
            core: ThemeCore(
                background: HSLColor(h: 150, s: 30, l: 10),
                text: HSLColor(h: 120, s: 20, l: 90),
                primary: HSLColor(h: 150, s: 60, l: 45)
            ),
            backgroundImageName: "forest",
            scrimOpacity: 0.26
        ),
        AppTheme(
            id: "clearsky",
            name: "Clear Sky Vibes",
            emoji: "✨",
            fontChoice: .comfortaa,
            core: ThemeCore(
                background: HSLColor(h: 228, s: 37, l: 8),
                text: HSLColor(h: 185, s: 100, l: 72),
                primary: HSLColor(h: 300, s: 100, l: 60)
            ),
            backgroundImageName: "clearsky",
            scrimOpacity: 0.16
        ),
        AppTheme(
            id: "quiethorizon",
            name: "Quiet Horizon",
            emoji: "🌅",
            fontChoice: .lora,
            core: ThemeCore(
                background: HSLColor(h: 0, s: 7, l: 22),
                text: HSLColor(h: 0, s: 0, l: 100),
                primary: HSLColor(h: 170, s: 15, l: 39)
            ),
            backgroundImageName: "quiethorizon",
            scrimOpacity: 0.30
        ),
        AppTheme(
            id: "silenttorii",
            name: "Silent Torii",
            emoji: "⛩️",
            fontChoice: .dmSans,
            core: ThemeCore(
                background: HSLColor(h: 0, s: 7, l: 22),
                text: HSLColor(h: 0, s: 0, l: 100),
                primary: HSLColor(h: 3, s: 62, l: 50)
            ),
            backgroundImageName: "silenttorii",
            scrimOpacity: 0.26
        ),
    ]

    /// A built-in preset, or Glass for anything unknown.
    static func theme(id: String?) -> AppTheme {
        guard let id, let match = all.first(where: { $0.id == id }) else { return glass }
        return match
    }

    /// Resolves a stored conversation theme id against custom themes first,
    /// then the built-in presets, falling back to Glass.
    @MainActor
    static func resolved(id: String?) -> AppTheme {
        guard let id, !id.isEmpty else { return glass }
        if let custom = CustomThemeStore.shared.theme(id: id) {
            return custom
        }
        return theme(id: id)
    }

    /// What to store on a contact: nil for Glass (the default), otherwise a
    /// recognized preset id or a custom theme id.
    static func storedID(for id: String?) -> String? {
        guard let id, !id.isEmpty else { return nil }
        if id == glassID || id == "builtin.glass" { return nil }
        if id.hasPrefix(customPrefix), id.count > customPrefix.count { return id }
        if let match = all.first(where: { $0.id == id }), !match.isGlass { return match.id }
        return nil
    }
}

/// The bundled wallpapers a custom theme can borrow, keyed by file name.
struct ThemeWallpaperOption: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
}

enum ThemeWallpapers {
    static let all: [ThemeWallpaperOption] = [
        .init(id: "pink", name: "Pink"),
        .init(id: "kawaii", name: "Kawaii"),
        .init(id: "mspaint", name: "MS Paint"),
        .init(id: "sky", name: "Sky"),
        .init(id: "motherboard", name: "Motherboard"),
        .init(id: "ocean", name: "Ocean"),
        .init(id: "galaxy", name: "Galaxy"),
        .init(id: "forest", name: "Forest"),
        .init(id: "clearsky", name: "Clear Sky"),
        .init(id: "silenttorii", name: "Silent Torii"),
        .init(id: "quiethorizon", name: "Quiet Horizon"),
        .init(id: "thequest", name: "The Quest"),
    ]

    static func name(for id: String?) -> String? {
        guard let id else { return nil }
        return all.first(where: { $0.id == id })?.name
    }
}

/// Loads the bundled theme wallpapers out of the Swift package.
@MainActor
enum ThemeImages {
    private static let cache = NSCache<NSString, UIImage>()

    static func image(named name: String?) -> UIImage? {
        guard let name, !name.isEmpty else { return nil }
        if let cached = cache.object(forKey: name as NSString) { return cached }
        let url = Bundle.module.url(forResource: name, withExtension: "jpg", subdirectory: "Themes")
            ?? Bundle.module.url(forResource: name, withExtension: "jpg")
        guard let url, let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: name as NSString)
        return image
    }
}

// MARK: - Environment

private struct AppThemeKey: EnvironmentKey {
    static let defaultValue = AppTheme.glass
}

extension EnvironmentValues {
    /// The theme of the conversation currently on screen. Glass everywhere else.
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}
