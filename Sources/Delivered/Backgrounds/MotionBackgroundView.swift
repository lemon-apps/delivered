import SwiftUI

/// A live look, drawn locally with Canvas.
///
/// Performance rules (so every effect holds 60 fps without heating the app):
/// - one Canvas per effect driven by `TimelineView(.animation)` at a 60 fps cap
///   (30 fps in Low Power Mode), paused when the app isn't active;
/// - `rendersAsynchronously: true` so presenting frames never blocks the UI;
/// - no per-frame filters, shadows or `drawLayer` blurs — Aurora softens with
///   layered translucent bands instead;
/// - batched drawing: Snowfall is 3 fills (one path per depth layer), Rain is
///   2 strokes plus one splash fill, Starfield is small circles plus two
///   shooting stars;
/// - stateless, deterministic math — nothing is allocated or retained per frame.
struct MotionBackgroundView: View {
    let effect: MotionEffect
    var animated = true
    var densityScale: Double = 1
    var maxFPS: Double = 60

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    private static let stillTime: TimeInterval = 75

    private var shouldAnimate: Bool {
        animated && !reduceMotion && scenePhase == .active
    }

    private var density: Double {
        densityScale * (lowPowerMode ? 0.6 : 1)
    }

    private var frameInterval: Double {
        1 / (lowPowerMode ? min(maxFPS, 30) : maxFPS)
    }

    var body: some View {
        ZStack {
            MotionBackdrop(effect: effect, dark: colorScheme == .dark)
            if shouldAnimate {
                TimelineView(.animation(minimumInterval: frameInterval)) { timeline in
                    canvas(
                        at: timeline.date.timeIntervalSinceReferenceDate,
                        density: density
                    )
                }
            } else {
                canvas(at: Self.stillTime, density: density)
            }
        }
        .accessibilityHidden(true)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
    }

    private func canvas(at time: TimeInterval, density: Double) -> some View {
        Canvas(opaque: false, rendersAsynchronously: true) { context, size in
            MotionPainter.draw(
                effect: effect,
                dark: colorScheme == .dark,
                time: time,
                size: size,
                density: density,
                context: &context
            )
        }
    }
}

// MARK: - Backdrops

/// Soft static gradient behind the moving particles. Each look has a light
/// and dark rendition so the app's chrome (back button, labels) stays legible.
private struct MotionBackdrop: View {
    let effect: MotionEffect
    let dark: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                stops: stops,
                startPoint: .top,
                endPoint: .bottom
            )
            glow
        }
        .accessibilityHidden(true)
    }

    private var stops: [Gradient.Stop] {
        triples.map { stop in
            Gradient.Stop(
                color: Color(red: stop.1, green: stop.2, blue: stop.3),
                location: stop.0
            )
        }
    }

    private var triples: [(Double, Double, Double, Double)] {
        switch effect {
        case .snowfall:
            return dark
                ? [(0, 0.035, 0.09, 0.19), (0.55, 0.08, 0.17, 0.30), (1, 0.14, 0.25, 0.39)]
                : [(0, 0.66, 0.79, 0.92), (0.55, 0.78, 0.87, 0.96), (1, 0.91, 0.95, 0.985)]
        case .starfield:
            return dark
                ? [(0, 0.015, 0.025, 0.085), (0.55, 0.04, 0.065, 0.17), (1, 0.075, 0.10, 0.25)]
                : [(0, 0.50, 0.58, 0.88), (0.55, 0.63, 0.65, 0.90), (1, 0.83, 0.80, 0.94)]
        case .aurora:
            return dark
                ? [(0, 0.015, 0.04, 0.095), (0.5, 0.03, 0.08, 0.18), (1, 0.045, 0.12, 0.23)]
                : [(0, 0.84, 0.91, 0.95), (0.5, 0.89, 0.90, 0.97), (1, 0.935, 0.915, 0.975)]
        case .rain:
            return dark
                ? [(0, 0.03, 0.06, 0.10), (0.55, 0.06, 0.105, 0.16), (1, 0.095, 0.15, 0.215)]
                : [(0, 0.65, 0.75, 0.83), (0.55, 0.73, 0.81, 0.87), (1, 0.85, 0.895, 0.925)]
        }
    }

    @ViewBuilder
    private var glow: some View {
        switch effect {
        case .starfield:
            RadialGradient(
                colors: [
                    Color(red: 0.52, green: 0.62, blue: 1.0).opacity(dark ? 0.18 : 0.15),
                    .clear,
                ],
                center: UnitPoint(x: 0.25, y: 0.2),
                startRadius: 0,
                endRadius: 380
            )
        case .snowfall:
            RadialGradient(
                colors: [
                    Color.white.opacity(dark ? 0.10 : 0.22),
                    .clear,
                ],
                center: UnitPoint(x: 0.5, y: 0.12),
                startRadius: 0,
                endRadius: 380
            )
        case .aurora:
            RadialGradient(
                colors: [
                    Color(red: 0.25, green: 0.85, blue: 0.72).opacity(dark ? 0.14 : 0.12),
                    .clear,
                ],
                center: UnitPoint(x: 0.3, y: 0.3),
                startRadius: 0,
                endRadius: 420
            )
        case .rain:
            EmptyView()
        }
    }
}

// MARK: - Painter

private enum MotionPainter {
    static func draw(
        effect: MotionEffect,
        dark: Bool,
        time t: Double,
        size: CGSize,
        density: Double,
        context: inout GraphicsContext
    ) {
        let w = max(size.width, 1)
        let h = max(size.height, 1)
        let u = max(0.35, min(w, h) / 440)

        func count(_ base: Int) -> Int {
            max(1, Int(Double(base) * density))
        }

        switch effect {
        case .snowfall:
            drawSnowfall(&context, w: w, h: h, u: u, t: t, n: count(60))
        case .starfield:
            drawStars(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(96))
        case .aurora:
            drawAurora(&context, w: w, h: h, u: u, t: t, dark: dark, ribbons: count(3))
        case .rain:
            drawRain(&context, w: w, h: h, u: u, t: t, dark: dark, near: count(34), far: count(62))
        }
    }

    // MARK: Snowfall

    /// Three depth layers, each drawn as one batched path of plain white
    /// flakes — no halos, no shadows, three fills per frame.
    private static func drawSnowfall(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, n: Int
    ) {
        struct Layer {
            let share: Double
            let size: ClosedRange<Double>
            let speed: ClosedRange<Double>
            let alpha: Double
            let sway: ClosedRange<Double>
            let drift: Double
        }
        let layers = [
            Layer(share: 0.48, size: 1.0...1.8, speed: 0.018...0.032, alpha: 0.50, sway: 5...13, drift: 0.0015),
            Layer(share: 0.34, size: 2.1...3.1, speed: 0.038...0.055, alpha: 0.75, sway: 9...20, drift: -0.0022),
            Layer(share: 0.18, size: 3.7...5.6, speed: 0.062...0.086, alpha: 0.95, sway: 14...26, drift: 0.0030),
        ]
        var index = 0
        for layer in layers {
            let layerCount = max(1, Int((Double(n) * layer.share).rounded()))
            var path = Path()
            for _ in 0..<layerCount {
                let i = index
                index += 1
                let size = (layer.size.lowerBound
                    + (layer.size.upperBound - layer.size.lowerBound) * rnd(i, 11)) * u
                let speed = layer.speed.lowerBound
                    + (layer.speed.upperBound - layer.speed.lowerBound) * rnd(i, 12)
                let phase = rnd(i, 13) * 2 * .pi
                let swayAmp = (layer.sway.lowerBound
                    + (layer.sway.upperBound - layer.sway.lowerBound) * rnd(i, 14)) * u
                let swayFreq = 0.30 + rnd(i, 15) * 0.45
                let x0 = rnd(i, 16) * (w + 36)
                let x = wrapped(x0 + t * layer.drift * w + sin(t * swayFreq + phase) * swayAmp,
                                span: w + 36) - 18
                let progress = frac(rnd(i, 17) + t * speed)
                let y = progress * (h + 36) - 18
                let r = size
                path.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }
            context.fill(path, with: .color(.white.opacity(layer.alpha)))
        }
    }

    // MARK: Starfield

    /// Plain twinkling circles; the rare bright star gets one soft circle.
    /// Two deterministic shooting stars streak across every few seconds.
    private static func drawStars(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, n: Int
    ) {
        let warm = Color(red: 1.0, green: 0.92, blue: 0.78)
        let cool = Color(red: 0.80, green: 0.89, blue: 1.0)
        for i in 0..<n {
            let drift = 0.0005 + rnd(i, 51) * 0.0011
            let x = frac(rnd(i, 52) + t * drift) * w
            let y = (0.02 + rnd(i, 53) * 0.96) * h
            let roll = rnd(i, 54)
            let radius = (0.55 + pow(roll, 2.4) * 1.9) * u * (dark ? 1 : 1.12)
            let twinkleFreq = 0.35 + rnd(i, 55) * 0.95
            let phase = rnd(i, 56) * 2 * .pi
            let twinkle = 0.40 + 0.60 * pow(0.5 + 0.5 * sin(t * twinkleFreq + phase), 1.4)
            let tintRoll = rnd(i, 57)
            let tint: Color = tintRoll < 0.16 ? warm : (tintRoll < 0.34 ? cool : .white)
            let alpha = twinkle * (dark ? 0.95 : 0.90)

            if roll > 0.90 {
                // One soft circle behind the brightest stars — no gradients.
                fillCircle(&context, x: x, y: y, radius: radius * 3.4,
                           color: tint.opacity(0.16 * alpha))
            }
            fillCircle(&context, x: x, y: y, radius: radius, color: tint.opacity(alpha))
        }

        drawShootingStars(&context, w: w, h: h, u: u, t: t)
    }

    /// Sparse, deterministic meteors: a gradient tail plus a bright head,
    /// fading in and out over roughly a second, one every few seconds.
    private static func drawShootingStars(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double
    ) {
        for i in 0..<2 {
            let period = 8 + rnd(i, 131) * 7 // 8–15 s between appearances
            let duration = 0.9 + rnd(i, 132) * 0.5
            let offset = rnd(i, 133) * period
            let local = (t + offset).truncatingRemainder(dividingBy: period)
            guard local >= 0, local < duration else { continue }
            let p = local / duration
            let envelope = sin(.pi * p)

            let startX = (0.12 + rnd(i, 134) * 0.5) * w
            let startY = (0.05 + rnd(i, 135) * 0.16) * h
            let sign: Double = i % 2 == 0 ? 1 : -1
            let dx = 0.86 * sign
            let dy = 0.51 // about 31° below horizontal
            let travel = (0.45 + rnd(i, 136) * 0.25) * w
            let ease = 1 - pow(1 - p, 2.2)
            let headX = startX + dx * travel * ease
            let headY = startY + dy * travel * ease
            let tailLength = (90 + rnd(i, 137) * 50) * u
            let tailX = headX - dx * tailLength
            let tailY = headY - dy * tailLength

            var path = Path()
            path.move(to: CGPoint(x: headX, y: headY))
            path.addLine(to: CGPoint(x: tailX, y: tailY))
            context.stroke(
                path,
                with: .linearGradient(
                    Gradient(colors: [
                        .white.opacity(0.90 * envelope),
                        .white.opacity(0),
                    ]),
                    startPoint: CGPoint(x: headX, y: headY),
                    endPoint: CGPoint(x: tailX, y: tailY)
                ),
                style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round)
            )
            fillCircle(&context, x: headX, y: headY, radius: 4.5 * u,
                       color: .white.opacity(0.18 * envelope))
            fillCircle(&context, x: headX, y: headY, radius: 1.4 * u,
                       color: .white.opacity(min(1, envelope)))
        }
    }

    // MARK: Aurora

    /// Flowing ribbons softened with three layered translucent bands per
    /// ribbon — visually close to a blur, but with zero per-frame filters.
    private static func drawAurora(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, ribbons: Int
    ) {
        let palette: [Color] = [
            Color(red: 0.30, green: 0.94, blue: 0.74),
            Color(red: 0.34, green: 0.78, blue: 1.0),
            Color(red: 0.67, green: 0.51, blue: 1.0),
        ]
        let count = min(max(ribbons, 2), 3)
        let step = 16 * u

        for k in 0..<count {
            let baseY = 0.20 + Double(k) * 0.085 + rnd(k, 61) * 0.05
            let span = 0.30 + (Double(k % 2) * 0.05) + rnd(k, 62) * 0.06
            let speed = 0.055 + rnd(k, 63) * 0.035
            let phase = Double(k) * 1.7 + rnd(k, 64) * 1.4
            let color = palette[k % palette.count]
            let ribbonAlpha = (dark ? 0.50 : 0.34) * (0.86 + rnd(k, 65) * 0.30)

            // Top and bottom curves for the full band, computed once.
            var topPoints: [CGPoint] = []
            var bottomPoints: [CGPoint] = []
            var minY = h
            var maxY = 0.0
            var x = -40 * u
            let endX = w + 40 * u
            while x <= endX {
                let xn = x / w
                let top = (
                    baseY
                    + sin(xn * 5.2 + t * speed + phase) * 0.055
                    + sin(xn * 13.0 - t * speed * 0.72 + phase * 1.9) * 0.020
                ) * h
                let thickness = span * h * (0.78 + 0.22 * sin(xn * 6.4 + t * speed * 1.3 + phase * 0.6))
                topPoints.append(CGPoint(x: x, y: top))
                bottomPoints.append(CGPoint(x: x, y: top + thickness))
                minY = min(minY, top)
                maxY = max(maxY, top + thickness)
                x += step
            }
            guard topPoints.count > 1 else { continue }

            // Three bands: wide+faint, medium, narrow+bright.
            let bands: [(factor: Double, alphaScale: Double)] = [
                (1.00, 0.30),
                (0.66, 0.55),
                (0.38, 0.85),
            ]
            for band in bands {
                let inset = (1 - band.factor) / 2
                var path = Path()
                path.move(to: CGPoint(
                    x: topPoints[0].x,
                    y: topPoints[0].y + (bottomPoints[0].y - topPoints[0].y) * inset
                ))
                for index in 1..<topPoints.count {
                    let top = topPoints[index].y
                    let bottom = bottomPoints[index].y
                    path.addLine(to: CGPoint(x: topPoints[index].x, y: top + (bottom - top) * inset))
                }
                for index in topPoints.indices.reversed() {
                    let top = topPoints[index].y
                    let bottom = bottomPoints[index].y
                    path.addLine(to: CGPoint(
                        x: bottomPoints[index].x,
                        y: bottom - (bottom - top) * inset
                    ))
                }
                path.closeSubpath()

                let alpha = ribbonAlpha * band.alphaScale
                context.fill(
                    path,
                    with: .linearGradient(
                        Gradient(stops: [
                            .init(color: color.opacity(0), location: 0),
                            .init(color: color.opacity(alpha * 0.55), location: 0.22),
                            .init(color: color.opacity(alpha), location: 0.46),
                            .init(color: color.opacity(alpha * 0.45), location: 0.78),
                            .init(color: color.opacity(0), location: 1),
                        ]),
                        startPoint: CGPoint(x: 0, y: minY),
                        endPoint: CGPoint(x: 0, y: maxY)
                    )
                )
            }
        }
    }

    // MARK: Rain

    /// Two batched layers (far mist, near streaks) sharing one wind slant so
    /// every drop travels along the angle it is drawn at, plus small ripples
    /// where the near drops land.
    private static func drawRain(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool,
        near nearCount: Int, far farCount: Int
    ) {
        // A slow gust sways the shared slant a few degrees.
        let slant = 0.20 + 0.05 * sin(t * 0.07)
        let travel = h + 80

        var nearPath = Path()
        var splashPath = Path()
        var farPath = Path()

        for i in 0..<nearCount {
            let speed = 0.32 + rnd(i, 211) * 0.10
            let progress = frac(rnd(i, 212) + t * speed)
            let fall = progress * travel
            let y = fall - 40
            let x = rnd(i, 213) * (w + 160) - 80 - slant * fall
            let length = (22 + rnd(i, 214) * 12) * u
            nearPath.move(to: CGPoint(x: x, y: y))
            nearPath.addLine(to: CGPoint(x: x - length * slant, y: y + length))

            // A ripple where the drop reaches the bottom edge.
            if progress > 0.92 {
                let splashProgress = (progress - 0.92) / 0.08
                let bottomY = h - 8
                let splashX = y < bottomY ? x - slant * (bottomY - y) : x
                let radius = (2.5 + 4.5 * splashProgress) * u
                splashPath.addEllipse(in: CGRect(
                    x: splashX - radius,
                    y: bottomY - radius * 0.35,
                    width: radius * 2,
                    height: radius * 0.7
                ))
            }
        }

        for i in 0..<farCount {
            let speed = 0.17 + rnd(i, 221) * 0.08
            let progress = frac(rnd(i, 222) + t * speed)
            let fall = progress * travel
            let y = fall - 40
            let x = rnd(i, 223) * (w + 160) - 80 - slant * fall
            let length = (11 + rnd(i, 224) * 8) * u
            farPath.move(to: CGPoint(x: x, y: y))
            farPath.addLine(to: CGPoint(x: x - length * slant, y: y + length))
        }

        let nearColor = Color.white.opacity(dark ? 0.55 : 0.50)
        let farColor = Color.white.opacity(dark ? 0.30 : 0.26)
        context.stroke(farPath, with: .color(farColor),
                       style: StrokeStyle(lineWidth: 0.8 * u, lineCap: .round))
        context.stroke(nearPath, with: .color(nearColor),
                       style: StrokeStyle(lineWidth: 1.3 * u, lineCap: .round))
        if !splashPath.isEmpty {
            context.fill(splashPath, with: .color(.white.opacity(0.16)))
        }
    }

    // MARK: Primitives

    private static func fillCircle(
        _ context: inout GraphicsContext,
        x: Double, y: Double, radius: Double, color: Color
    ) {
        guard radius > 0 else { return }
        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color))
    }

    /// Deterministic pseudo-random value in 0..<1 (stable across launches and devices).
    @inline(__always)
    private static func rnd(_ index: Int, _ salt: Int) -> Double {
        var x = UInt64(truncatingIfNeeded: index &* 374_761_393 &+ salt &* 668_265_263)
        x &+= 0x9E37_79B9_7F4A_7C15
        x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
        x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
        x ^= x >> 31
        return Double(x & 0xFF_FFFF) / Double(0xFF_FFFF)
    }

    private static func frac(_ value: Double) -> Double {
        value - floor(value)
    }

    private static func wrapped(_ value: Double, span: Double) -> Double {
        let r = value.truncatingRemainder(dividingBy: span)
        return r < 0 ? r + span : r
    }
}
