import SwiftUI

/// A living background. Drawn locally with Canvas at a calm 30 fps, paused
/// when the app is inactive, frozen to a still frame with Reduce Motion, and
/// thinned out at 15 fps in Low Power Mode.
struct MotionBackgroundView: View {
    let effect: MotionEffect
    var animated = true
    var densityScale: Double = 1
    var maxFPS: Double = 30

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
        1 / (lowPowerMode ? min(maxFPS, 15) : maxFPS)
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
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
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

/// Soft static gradient behind the moving particles. Each effect has a light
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
        case .embers:
            return dark
                ? [(0, 0.07, 0.025, 0.02), (0.6, 0.15, 0.055, 0.03), (1, 0.24, 0.09, 0.035)]
                : [(0, 0.97, 0.90, 0.83), (0.58, 0.95, 0.81, 0.70), (1, 0.90, 0.71, 0.57)]
        case .fireflies:
            return dark
                ? [(0, 0.02, 0.075, 0.05), (0.55, 0.045, 0.14, 0.095), (1, 0.07, 0.20, 0.13)]
                : [(0, 0.86, 0.93, 0.83), (0.55, 0.76, 0.86, 0.75), (1, 0.68, 0.80, 0.70)]
        case .starfield:
            return dark
                ? [(0, 0.015, 0.025, 0.085), (0.55, 0.04, 0.065, 0.17), (1, 0.075, 0.10, 0.25)]
                : [(0, 0.50, 0.58, 0.88), (0.55, 0.63, 0.65, 0.90), (1, 0.83, 0.80, 0.94)]
        case .aurora:
            return dark
                ? [(0, 0.015, 0.04, 0.095), (0.5, 0.03, 0.08, 0.18), (1, 0.045, 0.12, 0.23)]
                : [(0, 0.84, 0.91, 0.95), (0.5, 0.89, 0.90, 0.97), (1, 0.935, 0.915, 0.975)]
        case .petals:
            return dark
                ? [(0, 0.105, 0.05, 0.11), (0.55, 0.16, 0.075, 0.145), (1, 0.20, 0.10, 0.175)]
                : [(0, 0.90, 0.93, 0.975), (0.5, 0.97, 0.915, 0.925), (1, 0.99, 0.935, 0.895)]
        case .bokeh:
            return dark
                ? [(0, 0.035, 0.045, 0.085), (0.55, 0.065, 0.065, 0.12), (1, 0.09, 0.075, 0.135)]
                : [(0, 0.955, 0.93, 0.905), (0.55, 0.93, 0.91, 0.935), (1, 0.89, 0.92, 0.96)]
        case .rain:
            return dark
                ? [(0, 0.03, 0.06, 0.10), (0.55, 0.06, 0.105, 0.16), (1, 0.095, 0.15, 0.215)]
                : [(0, 0.65, 0.75, 0.83), (0.55, 0.73, 0.81, 0.87), (1, 0.85, 0.895, 0.925)]
        }
    }

    @ViewBuilder
    private var glow: some View {
        switch effect {
        case .embers:
            RadialGradient(
                colors: [
                    Color(red: 1.0, green: 0.52, blue: 0.20).opacity(dark ? 0.30 : 0.20),
                    .clear,
                ],
                center: UnitPoint(x: 0.5, y: 1.02),
                startRadius: 0,
                endRadius: 420
            )
        case .fireflies:
            RadialGradient(
                colors: [
                    Color(red: 0.92, green: 0.96, blue: 0.55).opacity(dark ? 0.13 : 0.18),
                    .clear,
                ],
                center: UnitPoint(x: 0.5, y: 0.55),
                startRadius: 0,
                endRadius: 420
            )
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
                    Color.white.opacity(dark ? 0.12 : 0.24),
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
        case .petals, .bokeh, .rain:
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
            drawSnowfall(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(62))
        case .embers:
            drawEmbers(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(50))
        case .fireflies:
            drawFireflies(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(28))
        case .starfield:
            drawStars(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(96))
        case .aurora:
            drawAurora(&context, w: w, h: h, u: u, t: t, dark: dark, ribbons: count(4))
        case .petals:
            drawPetals(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(34))
        case .bokeh:
            drawBokeh(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(16))
        case .rain:
            drawRain(&context, w: w, h: h, u: u, t: t, dark: dark, n: count(100))
        }
    }

    // MARK: Snowfall

    private static func drawSnowfall(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, n: Int
    ) {
        struct Layer {
            let share: Double
            let size: ClosedRange<Double>
            let speed: ClosedRange<Double>
            let opacity: Double
            let sway: ClosedRange<Double>
            let drift: Double
        }
        let layers = [
            Layer(share: 0.45, size: 1.0...1.8, speed: 0.018...0.032, opacity: 0.55, sway: 5...13, drift: 0.0015),
            Layer(share: 0.34, size: 2.1...3.1, speed: 0.038...0.055, opacity: 0.80, sway: 9...20, drift: -0.0022),
            Layer(share: 0.21, size: 3.7...5.6, speed: 0.062...0.086, opacity: 0.95, sway: 14...26, drift: 0.0030),
        ]
        let halo = Color(red: 0.42, green: 0.58, blue: 0.80)
        var index = 0
        for (layerIndex, layer) in layers.enumerated() {
            let layerCount = max(1, Int((Double(n) * layer.share).rounded()))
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
                let shimmer = 0.82 + 0.18 * sin(t * 0.9 + phase)
                let alpha = layer.opacity * shimmer
                let r = size

                if !dark {
                    // A soft cool rim keeps white flakes readable on the light sky.
                    fillCircle(
                        &context,
                        x: x, y: y + r * 0.18,
                        radius: r * 1.35,
                        color: halo.opacity(0.30 * layer.opacity)
                    )
                } else if layerIndex == 2 {
                    fillCircle(&context, x: x, y: y, radius: r * 2.3, color: .white.opacity(0.10 * alpha))
                }
                fillCircle(&context, x: x, y: y, radius: r, color: .white.opacity(alpha))
            }
        }
    }

    // MARK: Embers

    private static func drawEmbers(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, n: Int
    ) {
        let warmA = Color(red: 1.0, green: 0.63, blue: 0.28)
        let warmB = Color(red: 1.0, green: 0.45, blue: 0.16)
        let coreColor = Color(red: 1.0, green: 0.90, blue: 0.64)
        for i in 0..<n {
            let speed = 0.025 + rnd(i, 21) * 0.036
            let progress = frac(rnd(i, 22) + t * speed)
            let baseX = rnd(i, 23) * w
            let swayAmp = (10 + rnd(i, 24) * 26) * u
            let swayFreq = 0.35 + rnd(i, 25) * 0.55
            let phase = rnd(i, 26) * 2 * .pi
            let x = baseX + sin(t * swayFreq + phase) * swayAmp * (0.4 + 0.6 * progress)
            let y = h * (1.06 - progress * 1.12)
            let sizeRoll = rnd(i, 27)
            let radius = (0.95 + sizeRoll * sizeRoll * 2.6) * u
            let envelope = pow(max(0, sin(.pi * progress)), 0.65)
            let flicker = 0.72 + 0.28 * sin(t * (2.0 + rnd(i, 28) * 2.4) + phase * 3)
            let alpha = envelope * flicker
            guard alpha > 0.01 else { continue }
            let color = i % 3 == 0 ? warmA : warmB
            let haloRadius = radius * (dark ? 5.0 : 4.2)
            fillGlow(
                &context, x: x, y: y, radius: haloRadius,
                colors: [
                    color.opacity((dark ? 0.56 : 0.54) * alpha),
                    color.opacity((dark ? 0.22 : 0.20) * alpha),
                    color.opacity(0),
                ]
            )
            fillCircle(&context, x: x, y: y, radius: radius, color: color.opacity(min(1, alpha * 1.1)))
            if sizeRoll > 0.72 {
                fillCircle(&context, x: x, y: y, radius: radius * 0.48, color: coreColor.opacity(alpha))
            }
        }
    }

    // MARK: Fireflies

    private static func drawFireflies(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, n: Int
    ) {
        let glowColor = dark
            ? Color(red: 0.85, green: 0.97, blue: 0.48)
            : Color(red: 0.93, green: 0.80, blue: 0.22)
        let coreColor = dark
            ? Color(red: 1.0, green: 0.99, blue: 0.78)
            : Color(red: 1.0, green: 0.96, blue: 0.66)
        for i in 0..<n {
            let baseX = (0.06 + rnd(i, 31) * 0.88) * w
            let baseY = (0.14 + rnd(i, 32) * 0.76) * h
            let ax = (0.035 + rnd(i, 33) * 0.065) * w
            let ay = (0.03 + rnd(i, 34) * 0.06) * h
            let fx = 0.10 + rnd(i, 35) * 0.14
            let fy = 0.08 + rnd(i, 36) * 0.12
            let px = rnd(i, 37) * 2 * .pi
            let py = rnd(i, 38) * 2 * .pi
            let x = baseX + sin(t * fx + px) * ax + sin(t * fx * 0.43 + py) * ax * 0.35
            let y = baseY + cos(t * fy + py) * ay + cos(t * fy * 0.57 + px) * ay * 0.28
            let pulse = pow(max(0, sin(t * (0.36 + rnd(i, 39) * 0.30) + rnd(i, 40) * 2 * .pi)), 2)
            let alpha = 0.28 + 0.72 * pulse
            let radius = (1.0 + rnd(i, 41) * 1.3) * u * (dark ? 1 : 1.1)
            let halo = (7.5 + rnd(i, 42) * 5.5) * u
            fillGlow(
                &context, x: x, y: y, radius: halo,
                colors: [
                    glowColor.opacity((dark ? 0.64 : 0.74) * alpha),
                    glowColor.opacity((dark ? 0.25 : 0.30) * alpha),
                    glowColor.opacity(0),
                ]
            )
            fillCircle(&context, x: x, y: y, radius: radius, color: coreColor.opacity(min(1, alpha * 1.15)))
        }
    }

    // MARK: Starfield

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
            if roll > 0.84 {
                let halo = radius * 5.2
                fillGlow(
                    &context, x: x, y: y, radius: halo,
                    colors: [
                        tint.opacity((dark ? 0.32 : 0.38) * alpha),
                        tint.opacity((dark ? 0.10 : 0.14) * alpha),
                        tint.opacity(0),
                    ]
                )
                if roll > 0.94 {
                    // A rare four-point sparkle for the brightest stars.
                    let arm = radius * 3.6
                    let path = sparklePath(x: x, y: y, arm: arm, waist: radius * 0.55)
                    context.fill(path, with: .color(tint.opacity(0.72 * alpha)))
                }
            }
            fillCircle(&context, x: x, y: y, radius: radius, color: tint.opacity(alpha))
        }
    }

    private static func sparklePath(x: Double, y: Double, arm: Double, waist: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x, y: y - arm))
        path.addQuadCurve(to: CGPoint(x: x + arm, y: y), control: CGPoint(x: x + waist, y: y - waist))
        path.addQuadCurve(to: CGPoint(x: x, y: y + arm), control: CGPoint(x: x + waist, y: y + waist))
        path.addQuadCurve(to: CGPoint(x: x - arm, y: y), control: CGPoint(x: x - waist, y: y + waist))
        path.addQuadCurve(to: CGPoint(x: x, y: y - arm), control: CGPoint(x: x - waist, y: y - waist))
        path.closeSubpath()
        return path
    }

    // MARK: Aurora

    private static func drawAurora(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, ribbons: Int
    ) {
        let palette: [Color] = [
            Color(red: 0.30, green: 0.94, blue: 0.74),
            Color(red: 0.34, green: 0.78, blue: 1.0),
            Color(red: 0.67, green: 0.51, blue: 1.0),
            Color(red: 0.45, green: 0.90, blue: 0.86),
        ]
        let count = min(max(ribbons, 2), 4)
        let blur = (dark ? 24.0 : 22.0) * u
        for k in 0..<count {
            let baseY = 0.20 + Double(k) * 0.075 + rnd(k, 61) * 0.05
            let span = 0.30 + (Double(k % 2) * 0.05) + rnd(k, 62) * 0.06
            let speed = 0.055 + rnd(k, 63) * 0.035
            let phase = Double(k) * 1.7 + rnd(k, 64) * 1.4
            let color = palette[k % palette.count]
            let alpha = (dark ? 0.50 : 0.32) * (0.86 + rnd(k, 65) * 0.30)

            var topPoints: [CGPoint] = []
            var bottomPoints: [CGPoint] = []
            var minY = h
            var maxY = 0.0
            let startX = -40 * u
            let endX = w + 40 * u
            var x = startX
            while x <= endX {
                let xn = (x / w)
                let top = (
                    baseY
                    + sin(xn * 5.2 + t * speed + phase) * 0.055
                    + sin(xn * 13.0 - t * speed * 0.72 + phase * 1.9) * 0.020
                ) * h
                let thickness = span * h * (0.78 + 0.22 * sin(xn * 6.4 + t * speed * 1.3 + phase * 0.6))
                let bottom = top + thickness
                topPoints.append(CGPoint(x: x, y: top))
                bottomPoints.append(CGPoint(x: x, y: bottom))
                minY = min(minY, top)
                maxY = max(maxY, bottom)
                x += 14 * u
            }
            guard let firstTop = topPoints.first, let lastBottom = bottomPoints.last else { continue }
            var path = Path()
            path.move(to: firstTop)
            for point in topPoints.dropFirst() { path.addLine(to: point) }
            for point in bottomPoints.reversed() { path.addLine(to: point) }
            path.addLine(to: lastBottom)
            path.closeSubpath()

            let shading = GraphicsContext.Shading.linearGradient(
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
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: blur))
                layer.fill(path, with: shading)
            }
        }
    }

    // MARK: Petals

    private static func drawPetals(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, n: Int
    ) {
        let palette: [Color] = dark
            ? [
                Color(red: 0.98, green: 0.72, blue: 0.80),
                Color(red: 0.96, green: 0.60, blue: 0.71),
                Color(red: 0.98, green: 0.82, blue: 0.85),
            ]
            : [
                Color(red: 0.92, green: 0.47, blue: 0.62),
                Color(red: 0.96, green: 0.62, blue: 0.73),
                Color(red: 0.88, green: 0.38, blue: 0.55),
            ]
        for i in 0..<n {
            let speed = 0.028 + rnd(i, 71) * 0.030
            let progress = frac(rnd(i, 72) + t * speed)
            let baseX = frac(rnd(i, 73) + t * (0.004 + rnd(i, 74) * 0.006)) * (w + 70)
            let swayAmp = (14 + rnd(i, 75) * 26) * u
            let swayFreq = 0.55 + rnd(i, 76) * 0.55
            let phase = rnd(i, 77) * 2 * .pi
            let x = baseX + sin(t * swayFreq + phase) * swayAmp - 35
            let y = progress * (h + 56) - 28
            let rx = (4.0 + rnd(i, 78) * 4.4) * u
            let ry = rx * (0.56 + rnd(i, 79) * 0.16)
            let envelope = min(1, min(progress / 0.06, (1 - progress) / 0.06))
            let opacity = (0.84 + rnd(i, 80) * 0.14) * max(0, envelope)
            let rotateSpeed = 0.7 + rnd(i, 81) * 1.2
            let direction = i % 2 == 0 ? 1.0 : -1.0
            let flutter = 0.35 + 0.65 * abs(cos(t * (1.2 + rnd(i, 82) * 1.2) + phase))
            guard opacity > 0.01 else { continue }

            var petal = context
            petal.translateBy(x: x, y: y)
            petal.rotate(by: .radians(t * rotateSpeed * direction + phase))
            petal.scaleBy(x: flutter, y: 1)
            let rect = CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)
            petal.fill(Path(ellipseIn: rect), with: .color(palette[i % palette.count].opacity(opacity)))
            // A small shine along the petal's upper edge.
            let shine = CGRect(x: -rx * 0.55, y: -ry * 0.72, width: rx * 0.85, height: ry * 0.45)
            petal.fill(Path(ellipseIn: shine), with: .color(.white.opacity(0.18 * opacity)))
        }
    }

    // MARK: Bokeh

    private static func drawBokeh(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, n: Int
    ) {
        let palette: [Color] = [
            Color(red: 1.0, green: 0.77, blue: 0.45),
            Color(red: 0.98, green: 0.60, blue: 0.71),
            Color(red: 0.55, green: 0.82, blue: 1.0),
            Color(red: 0.77, green: 0.65, blue: 1.0),
            Color(red: 0.58, green: 0.91, blue: 0.81),
            Color.white,
        ]
        for i in 0..<n {
            let roll = rnd(i, 91)
            let radius = (16 + pow(roll, 1.7) * 62) * u
            let baseX = (rnd(i, 92) * 1.16 - 0.08) * w
            let baseY = (rnd(i, 93) * 1.12 - 0.06) * h
            let driftX = (0.035 + rnd(i, 94) * 0.05) * w
            let driftY = (0.025 + rnd(i, 95) * 0.035) * h
            let fx = 0.022 + rnd(i, 96) * 0.026
            let fy = 0.018 + rnd(i, 97) * 0.024
            let px = rnd(i, 98) * 2 * .pi
            let py = rnd(i, 99) * 2 * .pi
            let x = baseX + sin(t * fx + px) * driftX
            let y = baseY + cos(t * fy + py) * driftY
            let pulse = 0.82 + 0.18 * sin(t * (0.20 + rnd(i, 100) * 0.25) + px)
            let alpha = ((dark ? 0.24 : 0.26) + rnd(i, 101) * (dark ? 0.28 : 0.22)) * pulse
            let color = palette[i % palette.count]
            let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            let shading = GraphicsContext.Shading.radialGradient(
                Gradient(stops: [
                    .init(color: color.opacity(alpha * 0.40), location: 0),
                    .init(color: color.opacity(alpha * 0.62), location: 0.72),
                    .init(color: color.opacity(alpha * 0.95), location: 0.90),
                    .init(color: color.opacity(alpha * 0.35), location: 0.97),
                    .init(color: color.opacity(0), location: 1),
                ]),
                center: CGPoint(x: x, y: y),
                startRadius: 0,
                endRadius: radius
            )
            context.fill(Path(ellipseIn: rect), with: shading)
        }
    }

    // MARK: Rain

    private static func drawRain(
        _ context: inout GraphicsContext,
        w: Double, h: Double, u: Double, t: Double, dark: Bool, n: Int
    ) {
        for i in 0..<n {
            let near = i % 4 == 0
            let speed = near ? 0.30 + rnd(i, 111) * 0.10 : 0.20 + rnd(i, 111) * 0.11
            let progress = frac(rnd(i, 112) + t * speed)
            let baseX = (rnd(i, 113) * 1.10 - 0.05) * w
            let x = baseX - progress * 46 * u
            let length = (near ? 20.0 + rnd(i, 114) * 11 : 11 + rnd(i, 114) * 9) * u
            let y = progress * (h + 70) - 35
            let envelope = min(1, min(progress / 0.07, (1 - progress) / 0.07))
            let baseAlpha = near ? 0.60 : 0.38
            let alpha = baseAlpha * max(0, envelope) * (0.85 + 0.15 * sin(t * 1.3 + Double(i)))
            let width = (near ? 1.35 : 0.85) * u
            let color: Color = dark
                ? Color(red: 0.78, green: 0.88, blue: 0.98).opacity(alpha)
                : Color.white.opacity(alpha * 0.92)
            var path = Path()
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x - length * 0.20, y: y + length))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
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

    private static func fillGlow(
        _ context: inout GraphicsContext,
        x: Double, y: Double, radius: Double, colors: [Color]
    ) {
        guard radius > 0 else { return }
        let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
        let shading = GraphicsContext.Shading.radialGradient(
            Gradient(colors: colors),
            center: CGPoint(x: x, y: y),
            startRadius: 0,
            endRadius: radius
        )
        context.fill(Path(ellipseIn: rect), with: shading)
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
