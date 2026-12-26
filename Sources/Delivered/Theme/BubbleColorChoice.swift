import SwiftUI

/// Sent-bubble colour options for a theme. Each colour is a small
/// three-stop gradient derived from one HSV value, tuned so white text
/// stays readable. `blue` keeps the app's original iMessage-adjacent blue.
struct BubbleColorChoice: Identifiable, Hashable {
    let id: String
    let name: String
    let hue: Double
    let saturation: Double
    let brightness: Double

    private let exactBase: Color?
    private let exactLight: Color?
    private let exactDeep: Color?

    init(
        id: String,
        name: String,
        hue: Double,
        saturation: Double,
        brightness: Double,
        exact: (base: Color, light: Color, deep: Color)? = nil
    ) {
        self.id = id
        self.name = name
        self.hue = hue
        self.saturation = saturation
        self.brightness = brightness
        self.exactBase = exact?.base
        self.exactLight = exact?.light
        self.exactDeep = exact?.deep
    }

    static let defaultID = "blue"

    static let all: [BubbleColorChoice] = [
        .init(
            id: "blue",
            name: "Blue",
            hue: 0.5841,
            saturation: 0.958,
            brightness: 0.95,
            exact: (
                base: Color(red: 0.04, green: 0.49, blue: 0.95),
                light: Color(red: 0.20, green: 0.62, blue: 1.0),
                deep: Color(red: 0.0, green: 0.39, blue: 0.88)
            )
        ),
        .init(id: "indigo", name: "Indigo", hue: 0.675, saturation: 0.66, brightness: 0.78),
        .init(id: "violet", name: "Violet", hue: 0.765, saturation: 0.52, brightness: 0.72),
        .init(id: "plum", name: "Plum", hue: 0.86, saturation: 0.55, brightness: 0.62),
        .init(id: "berry", name: "Berry", hue: 0.93, saturation: 0.65, brightness: 0.66),
        .init(id: "rose", name: "Rose", hue: 0.965, saturation: 0.60, brightness: 0.76),
        .init(id: "red", name: "Red", hue: 0.998, saturation: 0.68, brightness: 0.78),
        .init(id: "coral", name: "Coral", hue: 0.025, saturation: 0.66, brightness: 0.72),
        .init(id: "amber", name: "Amber", hue: 0.075, saturation: 0.68, brightness: 0.64),
        .init(id: "jade", name: "Jade", hue: 0.40, saturation: 0.56, brightness: 0.50),
        .init(id: "teal", name: "Teal", hue: 0.49, saturation: 0.66, brightness: 0.50),
        .init(id: "slate", name: "Slate", hue: 0.60, saturation: 0.28, brightness: 0.50),
    ]

    static func option(for id: String?) -> BubbleColorChoice {
        guard let id, let match = all.first(where: { $0.id == id }) else { return all[0] }
        return match
    }

    var base: Color {
        exactBase ?? hsb(hue, saturation, brightness)
    }

    var light: Color {
        exactLight ?? hsb(
            ThreadBackground.wrapHue(hue - 0.004),
            min(1, saturation * 0.90),
            min(1, brightness * 1.03)
        )
    }

    var deep: Color {
        exactDeep ?? hsb(
            ThreadBackground.wrapHue(hue + 0.007),
            min(1, saturation * 1.04),
            brightness * 0.90
        )
    }

    /// The sent-bubble gradient: a soft top sheen into the base and a deeper
    /// bottom edge, matching the original blue app.
    var gradient: LinearGradient {
        LinearGradient(
            colors: [light, base, deep],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private func hsb(_ hue: Double, _ saturation: Double, _ brightness: Double) -> Color {
        Color(
            hue: ThreadBackground.wrapHue(hue),
            saturation: min(max(saturation, 0), 1),
            brightness: min(max(brightness, 0), 1)
        )
    }
}
