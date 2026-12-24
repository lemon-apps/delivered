import SwiftUI
import UIKit

/// A contact's photo, or their initials when there is no photo.
struct ContactAvatar: View {
    let contact: Contact
    var size: CGFloat = 52

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Group {
            if let data = contact.photoData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Palette.bubble.opacity(colorScheme == .dark ? 0.34 : 0.20),
                                Palette.sky.opacity(colorScheme == .dark ? 0.18 : 0.14),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay {
                        Text(contact.initials)
                            .font(.system(size: size * 0.38, weight: .semibold))
                            .foregroundStyle(
                                colorScheme == .dark ? Palette.sky : Palette.bubbleDeep
                            )
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            Circle()
                .strokeBorder(.white.opacity(0.32), lineWidth: 0.7)
        }
        .accessibilityHidden(true)
    }
}
