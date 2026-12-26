import SwiftUI
import UIKit

/// The full-bleed backdrop for a conversation wearing a Ditto theme: the
/// theme's background colour, its bundled wallpaper, and a soft wash of that
/// colour so text and glass stay readable. Glass falls back to the original
/// blue-glow backdrop.
struct ConversationBackdropView: View {
    let theme: AppTheme
    /// Extra colour wash for dense screens like Edit Person and the picker.
    var scrimBoost: Double = 0

    var body: some View {
        if theme.isGlass {
            DeliveredBackground()
        } else {
            GeometryReader { geometry in
                ZStack {
                    theme.backgroundColor

                    if let image = theme.backgroundImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                    }

                    theme.backgroundColor.opacity(min(1, theme.scrimOpacity + scrimBoost))

                    LinearGradient(
                        stops: [
                            .init(color: theme.backgroundColor.opacity(0.35), location: 0),
                            .init(color: .clear, location: 0.22),
                            .init(color: .clear, location: 0.78),
                            .init(color: theme.backgroundColor.opacity(0.40), location: 1),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipped()
            }
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
    }
}

/// Small square swatch of a theme: its wallpaper, background colour and a
/// sample bubble in the theme's primary with its font.
struct ThemeSwatch: View {
    let theme: AppTheme
    var cornerRadius: CGFloat = 12

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .bottomTrailing) {
                if theme.isGlass {
                    ZStack {
                        Color(.secondarySystemBackground)
                        RadialGradient(
                            colors: [Palette.bubble.opacity(0.30), Color.clear],
                            center: UnitPoint(x: 0.85, y: 0.10),
                            startRadius: 2,
                            endRadius: size.width * 0.9
                        )
                        RadialGradient(
                            colors: [Palette.bubbleDeep.opacity(0.22), Color.clear],
                            center: UnitPoint(x: 0.10, y: 0.95),
                            startRadius: 2,
                            endRadius: size.width * 0.8
                        )
                    }
                } else {
                    theme.backgroundColor
                    if let image = theme.backgroundImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size.width, height: size.height)
                            .clipped()
                    }
                    theme.backgroundColor.opacity(min(1, theme.scrimOpacity + 0.08))
                }

                Text("Aa")
                    .font(theme.fontChoice.font(.caption, weight: .semibold))
                    .foregroundStyle(theme.bubbleForegroundColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, max(4, size.width * 0.12))
                    .padding(.vertical, max(2, size.height * 0.06))
                    .background(
                        Capsule(style: .continuous)
                            .fill(theme.isGlass ? AnyShapeStyle(Palette.bubbleGradient) : AnyShapeStyle(theme.accentColor))
                    )
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(.white.opacity(0.24), lineWidth: 0.5)
                    }
                    .padding(max(3, size.width * 0.08))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(.white.opacity(0.28), lineWidth: 0.7)
        }
        .accessibilityHidden(true)
    }
}
