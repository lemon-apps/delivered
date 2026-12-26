import SwiftUI
import UIKit

/// The visual avatar for a person: emoji on a chosen colour, a photo, or
/// initials when neither is set.
struct AvatarCircle: View {
    let name: String
    var photoData: Data?
    var emoji: String?
    var colorID: String?
    var size: CGFloat = 52
    var showsBorder = true

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appTheme) private var theme

    private var bubble: BubbleColorChoice { theme.bubbleChoice }

    var body: some View {
        Group {
            if let emoji, !emoji.isEmpty {
                Circle()
                    .fill(AvatarPalette.color(for: colorID).gradient)
                    .overlay {
                        Text(emoji)
                            .font(.system(size: size * 0.54))
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
            } else if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                bubble.base.opacity(colorScheme == .dark ? 0.34 : 0.20),
                                bubble.light.opacity(colorScheme == .dark ? 0.18 : 0.14),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        Text(Contact.initials(for: name))
                            .font(.system(size: size * 0.38, weight: .semibold))
                            .foregroundStyle(
                                colorScheme == .dark ? bubble.light : bubble.deep
                            )
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            if showsBorder {
                Circle()
                    .strokeBorder(.white.opacity(0.32), lineWidth: size < 40 ? 0.6 : 0.7)
            }
        }
    }
}

/// A contact's avatar in the conversation list, thread header and search.
struct ContactAvatar: View {
    let contact: Contact
    var size: CGFloat = 52

    var body: some View {
        AvatarCircle(
            name: contact.name,
            photoData: contact.photoData,
            emoji: contact.avatarEmoji,
            colorID: contact.avatarColorID,
            size: size
        )
        .accessibilityHidden(true)
    }
}
