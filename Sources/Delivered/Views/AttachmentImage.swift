import SwiftUI
import UIKit

/// Loads a stored photo or GIF from disk and caches the decoded result.
/// Animated GIFs keep playing through a small UIKit image view.
struct AttachmentImage: View {
    let fileName: String
    var contentMode: UIView.ContentMode = .scaleAspectFill
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                AnimatedImageView(image: image, contentMode: contentMode)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Color.secondary.opacity(0.10)
            }
        }
        .task(id: fileName) {
            image = await ImageCache.shared.image(for: fileName)
        }
    }
}

struct AnimatedImageView: UIViewRepresentable {
    let image: UIImage
    var contentMode: UIView.ContentMode = .scaleAspectFill

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = contentMode
        view.clipsToBounds = true
        view.isAccessibilityElement = false
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        if view.contentMode != contentMode {
            view.contentMode = contentMode
        }
        if view.image !== image {
            view.image = image
            if image.images != nil {
                view.startAnimating()
            } else {
                view.stopAnimating()
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIImageView, context: Context) -> CGSize? {
        CGSize(
            width: proposal.width ?? uiView.image?.size.width ?? 100,
            height: proposal.height ?? uiView.image?.size.height ?? 100
        )
    }
}

/// Small preview for a photo or GIF waiting in the composer tray.
struct PendingThumbnail: View {
    let data: Data?

    var body: some View {
        if let data, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            Color.secondary.opacity(0.15)
        }
    }
}
