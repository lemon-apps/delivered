import SwiftUI

/// A custom colour backdrop defined by three simple inputs:
/// one hue, one Flat → Rich gradient amount, and one Light → Dark tone.
/// At `gradient == 0` the backdrop is a flat colour; as the slider rises a
/// diagonal two-hue gradient and corner glows fade in. Every value has light
/// and dark variants so the backdrop always fits the app's appearance.
struct ColorBackgroundView: View {
    let background: ThreadBackground

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            let recipe = Recipe(
                background: background,
                dark: colorScheme == .dark
            )
            ZStack {
                recipe.base
                recipe.diagonal
                recipe.topRightGlow(size: geometry.size)
                if recipe.showsSecondGlow {
                    recipe.bottomLeftGlow(size: geometry.size)
                }
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: - Recipe

    private struct Recipe {
        let background: ThreadBackground
        let dark: Bool

        var h: Double { background.hue }
        var g: Double { background.gradient }
        var t: Double { background.tone }

        /// Saturation rises a little with tone and gradient so "dark" also
        /// feels richer rather than muddy.
        var saturation: Double {
            dark
                ? mix(0.30, 0.62, t) + 0.08 * g
                : mix(0.10, 0.42, t) + 0.08 * g
        }

        var brightness: Double {
            dark ? mix(0.30, 0.07, t) : mix(0.99, 0.81, t)
        }

        var base: Color {
            c(h, saturation, brightness)
        }

        var diagonal: LinearGradient {
            let alpha = g * (dark ? 0.85 : 0.60)
            let topBrightness = min(1, brightness + (dark ? 0.10 : 0.06))
            let bottomBrightness = max(0, brightness - (dark ? brightness * 0.5 : 0.10))
            return LinearGradient(
                stops: [
                    .init(color: c(h + 0.05, saturation * 1.05, topBrightness, alpha), location: 0),
                    .init(color: c(h, saturation, brightness, alpha * 0.85), location: 0.5),
                    .init(color: c(h - 0.05, saturation * 1.10, bottomBrightness, alpha), location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }

        var showsSecondGlow: Bool { g > 0.45 }

        func topRightGlow(size: CGSize) -> RadialGradient {
            let alpha = g * (dark ? 0.55 : 0.38)
            let glowBrightness = dark ? mix(0.75, 0.55, t) : mix(0.97, 0.82, t)
            return RadialGradient(
                stops: [
                    .init(color: c(h, saturation * 1.10, glowBrightness, alpha), location: 0),
                    .init(color: c(h, saturation * 1.10, glowBrightness, alpha * 0.45), location: 0.48),
                    .init(color: c(h, saturation * 1.10, glowBrightness, 0), location: 1),
                ],
                center: UnitPoint(x: 0.86, y: 0.07),
                startRadius: 0,
                endRadius: size.width * 1.05
            )
        }

        func bottomLeftGlow(size: CGSize) -> RadialGradient {
            let amount = (g - 0.45) / 0.55
            let alpha = amount * (dark ? 0.45 : 0.30)
            let glowBrightness = dark ? mix(0.62, 0.44, t) : mix(0.92, 0.76, t)
            return RadialGradient(
                stops: [
                    .init(color: c(h + 0.07, saturation, glowBrightness, alpha), location: 0),
                    .init(color: c(h + 0.07, saturation, glowBrightness, alpha * 0.40), location: 0.5),
                    .init(color: c(h + 0.07, saturation, glowBrightness, 0), location: 1),
                ],
                center: UnitPoint(x: 0.06, y: 0.95),
                startRadius: 0,
                endRadius: size.width * 0.95
            )
        }

        func mix(_ a: Double, _ b: Double, _ value: Double) -> Double {
            let clamped = min(max(value, 0), 1)
            return a + (b - a) * clamped
        }

        func c(_ hue: Double, _ saturation: Double, _ brightness: Double, _ alpha: Double = 1) -> Color {
            Color(
                hue: ThreadBackground.wrapHue(hue),
                saturation: min(max(saturation, 0), 1),
                brightness: min(max(brightness, 0), 1),
                opacity: min(max(alpha, 0), 1)
            )
        }
    }
}
