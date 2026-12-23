import SwiftUI
import UIKit

/// A contact's photo, or their initials when there is no photo.
struct ContactAvatar: View {
    let contact: Contact
    var size: CGFloat = 52

    var body: some View {
        Group {
            if let data = contact.photoData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle()
                    .fill(Color.secondary.opacity(0.18))
                    .overlay {
                        Text(contact.initials)
                            .font(.system(size: size * 0.4, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}
