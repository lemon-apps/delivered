import SwiftUI

/// Our palette: a clear, iMessage-adjacent blue with a little depth for
/// Liquid Glass surfaces. Every accent in the app is derived from these.
enum Palette {
    static let bubble = Color(red: 0.04, green: 0.49, blue: 0.95)
    static let bubbleLight = Color(red: 0.20, green: 0.62, blue: 1.0)
    static let bubbleDeep = Color(red: 0.0, green: 0.39, blue: 0.88)
    static let sky = Color(red: 0.45, green: 0.78, blue: 1.0)
    static let onBubble = Color.white
    static let pin = Color(red: 1.0, green: 0.66, blue: 0.10)

    static let bubbleGradient = LinearGradient(
        colors: [bubbleLight, bubble, bubbleDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Sent bubbles hug the right edge with a slightly tucked bottom-right corner.
struct BubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(
            topLeadingRadius: 20,
            bottomLeadingRadius: 20,
            bottomTrailingRadius: 7,
            topTrailingRadius: 20,
            style: .continuous
        )
        .path(in: rect)
    }
}

/// A sent bubble in the active theme's bubble colour, with a soft top sheen
/// and a thin glass-like rim.
struct BubbleBackground: View {
    @Environment(\.appTheme) private var theme

    var body: some View {
        let bubble = theme.bubbleChoice
        BubbleShape()
            .fill(bubble.gradient)
            .overlay {
                BubbleShape()
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.16), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            }
            .overlay {
                BubbleShape()
                    .stroke(.white.opacity(0.24), lineWidth: 0.7)
            }
            .shadow(color: bubble.deep.opacity(0.28), radius: 8, y: 3)
    }
}

/// Calm tinted backdrop behind the content so floating glass has colour to
/// pick up in both light and dark mode. Its glow follows the theme's bubble
/// colour — the default blue theme reproduces the original app exactly.
struct DeliveredBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appTheme) private var theme

    var body: some View {
        let bubble = theme.bubbleChoice
        ZStack {
            Color(.systemBackground)
            RadialGradient(
                colors: [
                    bubble.base.opacity(colorScheme == .dark ? 0.30 : 0.16),
                    bubble.light.opacity(colorScheme == .dark ? 0.09 : 0.06),
                    .clear,
                ],
                center: UnitPoint(x: 0.88, y: 0.06),
                startRadius: 12,
                endRadius: 480
            )
            RadialGradient(
                colors: [
                    bubble.deep.opacity(colorScheme == .dark ? 0.26 : 0.10),
                    .clear,
                ],
                center: UnitPoint(x: 0.05, y: 0.96),
                startRadius: 12,
                endRadius: 430
            )
        }
        .ignoresSafeArea()
    }
}

/// The app-wide theme background, ready to use as a `.background` on any
/// screen or sheet. `nil` in the active theme means the bubble-tinted default.
struct ThemeBackdropView: View {
    @Environment(\.appTheme) private var theme
    var animated = true

    var body: some View {
        ThreadBackgroundView(background: theme.background, animated: animated)
            .ignoresSafeArea()
    }
}

/// "0:07" — minutes and seconds.
func durationText(_ seconds: TimeInterval) -> String {
    let total = max(0, Int(seconds.rounded(.down)))
    return String(format: "%d:%02d", total / 60, total % 60)
}
