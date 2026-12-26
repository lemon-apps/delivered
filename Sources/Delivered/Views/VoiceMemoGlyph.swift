import SwiftUI

/// The five-bar voice-memo mark shared with the app icon:
/// the middle bar is tallest, the next two are medium, and the outer bars are
/// the smallest.
struct VoiceMemoGlyph: View {
    @Environment(\.appTheme) private var theme
    var color: Color? = nil

    private var resolvedColor: Color { color ?? theme.bubbleChoice.base }

    private static let barHeights: [CGFloat] = [0.42, 0.72, 1.0, 0.72, 0.42]

    var body: some View {
        HStack(alignment: .center, spacing: 2.2) {
            ForEach(Array(Self.barHeights.enumerated()), id: \.offset) { _, factor in
                Capsule(style: .continuous)
                    .fill(resolvedColor)
                    .frame(width: 2.6, height: 19 * factor)
            }
        }
        .frame(width: 22, height: 20)
        .accessibilityHidden(true)
    }
}
