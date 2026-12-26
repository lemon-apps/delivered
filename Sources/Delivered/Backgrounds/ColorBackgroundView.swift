import SwiftUI

/// A customisable colour backdrop: one hue, one curated finish recipe, and
/// two mood inputs (depth and calm ↔ vivid). Each recipe derives its own
/// light and dark variants so a background always fits the app's appearance.
struct ColorBackgroundView: View {
    let background: ThreadBackground

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            let recipe = Recipe(
                background: background,
                dark: colorScheme == .dark,
                size: geometry.size
            )
            layers(recipe)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func layers(_ r: Recipe) -> some View {
        switch r.background.finish {
        case .glow:
            ZStack {
                r.c(r.h, r.dark ? r.mix(0.30, 0.46, r.v) : r.mix(0.03, 0.10, r.v), r.dark ? r.mix(0.17, 0.045, r.d) : r.mix(0.99, 0.89, r.d))
                let hot = r.glowBrightness
                let a1 = r.dark ? r.mix(0.42, 0.62, r.v) * r.mix(0.82, 1.05, r.d)
                                : r.mix(0.26, 0.40, r.v) * r.mix(0.85, 1.1, r.d)
                RadialGradient(
                    stops: [
                        .init(color: r.c(r.h, r.saturation, hot, min(a1, 0.82)), location: 0),
                        .init(color: r.c(r.h, r.saturation, hot, min(a1, 0.82) * 0.45), location: 0.48),
                        .init(color: r.c(r.h, r.saturation, hot, 0), location: 1),
                    ],
                    center: UnitPoint(x: 0.86, y: 0.07),
                    startRadius: 0,
                    endRadius: r.size.width * 1.12
                )
                let a2 = a1 * 0.82
                RadialGradient(
                    stops: [
                        .init(color: r.c(r.h + 0.07, r.saturation * 0.95, hot * 0.94, min(a2, 0.74)), location: 0),
                        .init(color: r.c(r.h + 0.07, r.saturation * 0.95, hot * 0.94, min(a2, 0.74) * 0.4), location: 0.5),
                        .init(color: r.c(r.h + 0.07, r.saturation * 0.95, hot * 0.94, 0), location: 1),
                    ],
                    center: UnitPoint(x: 0.06, y: 0.95),
                    startRadius: 0,
                    endRadius: r.size.width * 1.04
                )
            }
        case .fade:
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: fadeTop(r), location: 0),
                        .init(color: fadeMid(r), location: 0.5),
                        .init(color: fadeBottom(r), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                RadialGradient(
                    colors: [
                        Color.white.opacity(r.dark ? 0.07 : 0.16),
                        .clear,
                    ],
                    center: UnitPoint(x: 0.15, y: 0.08),
                    startRadius: 0,
                    endRadius: r.size.width * 0.95
                )
            }
        case .dusk:
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: duskStart(r), location: 0),
                        .init(color: duskMid(r), location: 0.52),
                        .init(color: duskEnd(r), location: 1),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                let accentAlpha = r.dark ? r.mix(0.28, 0.44, r.v) * r.mix(0.8, 1.1, r.d)
                                         : r.mix(0.18, 0.32, r.v) * r.mix(0.8, 1.1, r.d)
                RadialGradient(
                    colors: [
                        r.c(r.h + 0.12, r.saturation, r.dark ? 0.72 : 0.90, accentAlpha),
                        r.c(r.h + 0.12, r.saturation, r.dark ? 0.62 : 0.94, accentAlpha * 0.35),
                        .clear,
                    ],
                    center: UnitPoint(x: 0.86, y: 0.86),
                    startRadius: 0,
                    endRadius: r.size.width * 0.86
                )
            }
        case .mist:
            ZStack {
                r.c(r.h, r.dark ? r.mix(0.18, 0.42, r.v) : r.mix(0.04, 0.15, r.v), r.dark ? r.mix(0.14, 0.04, r.d) : r.mix(0.99, 0.89, r.d))
                let core = r.dark ? r.mix(0.54, 0.36, r.d) : r.mix(0.985, 0.86, r.d)
                let coreAlpha = r.dark ? r.mix(0.52, 0.86, r.v) : r.mix(0.60, 0.88, r.v)
                let edge = r.dark ? r.mix(0.34, 0.16, r.d) : r.mix(0.96, 0.78, r.d)
                RadialGradient(
                    stops: [
                        .init(color: r.c(r.h, r.saturation * 0.92, core, coreAlpha), location: 0),
                        .init(color: r.c(r.h + 0.025, r.saturation, edge, coreAlpha * 0.62), location: 0.42),
                        .init(color: r.c(r.h + 0.04, r.saturation * 0.9, edge, coreAlpha * 0.18), location: 0.78),
                        .init(color: r.c(r.h + 0.04, r.saturation * 0.9, edge, 0), location: 1),
                    ],
                    center: UnitPoint(x: 0.5, y: 0.43),
                    startRadius: 0,
                    endRadius: max(r.size.width, r.size.height) * 0.80
                )
            }
        case .mesh:
            ZStack {
                r.c(r.h, r.saturation * 0.7, meshBase(r))
                mesh(r)
            }
        }
    }

    // MARK: - Fade colours

    private func fadeTop(_ r: Recipe) -> Color {
        if r.dark {
            return r.c(r.h, r.saturation * 0.95, r.mix(0.31, 0.15, r.d))
        }
        return r.c(r.h, r.saturation * 0.50, r.mix(0.99, 0.92, r.d))
    }

    private func fadeMid(_ r: Recipe) -> Color {
        if r.dark {
            return r.c(r.h + 0.015, r.saturation, r.mix(0.21, 0.085, r.d))
        }
        return r.c(r.h + 0.015, r.saturation * 0.80, r.mix(0.965, 0.82, r.d))
    }

    private func fadeBottom(_ r: Recipe) -> Color {
        if r.dark {
            return r.c(r.h + 0.03, r.saturation, r.mix(0.12, 0.035, r.d))
        }
        return r.c(r.h + 0.03, r.saturation, r.mix(0.925, 0.70, r.d))
    }

    // MARK: - Dusk colours

    private func duskStart(_ r: Recipe) -> Color {
        if r.dark {
            return r.c(r.h, r.saturation * 0.95, r.mix(0.30, 0.14, r.d))
        }
        return r.c(r.h, r.saturation * 0.75, r.mix(0.985, 0.90, r.d))
    }

    private func duskMid(_ r: Recipe) -> Color {
        if r.dark {
            return r.c(r.h + 0.05, r.saturation, r.mix(0.21, 0.08, r.d))
        }
        return r.c(r.h + 0.05, r.saturation, r.mix(0.965, 0.82, r.d))
    }

    private func duskEnd(_ r: Recipe) -> Color {
        if r.dark {
            return r.c(r.h + 0.10, r.saturation * 1.04, r.mix(0.13, 0.045, r.d))
        }
        return r.c(r.h + 0.10, r.saturation * 1.04, r.mix(0.94, 0.72, r.d))
    }

    // MARK: - Mesh

    private func meshBase(_ r: Recipe) -> Double {
        r.dark ? r.mix(0.19, 0.07, r.d) : r.mix(0.96, 0.83, r.d)
    }

    private func mesh(_ r: Recipe) -> some View {
        let s = r.saturation
        let h = r.h
        let high = r.dark ? r.mix(0.30, 0.15, r.d) : r.mix(0.985, 0.92, r.d)
        let mid = r.dark ? r.mix(0.21, 0.085, r.d) : r.mix(0.955, 0.82, r.d)
        let low = r.dark ? r.mix(0.13, 0.035, r.d) : r.mix(0.92, 0.70, r.d)

        let colors: [Color] = [
            r.c(h - 0.07, s * 0.85, high),
            r.c(h - 0.01, s * 0.95, r.mix(high, mid, 0.35)),
            r.c(h + 0.06, s * 0.90, high),
            r.c(h + 0.03, s, mid),
            r.c(h, s * 0.85, r.mix(high, mid, 0.55)),
            r.c(h - 0.04, s, mid),
            r.c(h + 0.08, s * 0.90, low),
            r.c(h + 0.02, s, r.mix(mid, low, 0.5)),
            r.c(h + 0.11, s * 0.85, low),
        ]
        let points: [SIMD2<Float>] = [
            .init(0, 0), .init(0.55, 0), .init(1, 0),
            .init(0, 0.42), .init(0.46, 0.54), .init(1, 0.58),
            .init(0, 1), .init(0.58, 1), .init(1, 1),
        ]
        return MeshGradient(width: 3, height: 3, points: points, colors: colors)
            .frame(width: r.size.width, height: r.size.height)
    }

    // MARK: - Recipe

    private struct Recipe {
        let background: ThreadBackground
        let dark: Bool
        let size: CGSize

        var h: Double { background.hue }
        var d: Double { background.depth }
        var v: Double { background.vibrance }

        var saturation: Double {
            dark ? mix(0.28, 0.78, v) : mix(0.12, 0.66, v)
        }

        var glowBrightness: Double {
            dark ? mix(0.86, 0.58, d) : mix(0.97, 0.78, d)
        }

        func mix(_ a: Double, _ b: Double, _ t: Double) -> Double {
            let clamped = min(max(t, 0), 1)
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
