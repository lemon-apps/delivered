import SwiftUI
import UIKit

/// The one place threads and previews ask for a background. `nil` is the
/// app's standard blue-glow backdrop.
struct ThreadBackgroundView: View {
    let background: ThreadBackground?
    /// A staged photo picked in the editor that isn't saved to disk yet.
    var stagedPhotoData: Data? = nil
    var stagedPhotoID: UUID? = nil
    var animated: Bool = true
    var densityScale: Double = 1
    var maxFPS: Double = 60

    var body: some View {
        switch background {
        case nil:
            DeliveredBackground()
        case let background?:
            switch background.kind {
            case .color:
                ColorBackgroundView(background: background)
            case .motion:
                MotionBackgroundView(
                    effect: background.effect ?? .snowfall,
                    animated: animated,
                    densityScale: densityScale,
                    maxFPS: maxFPS
                )
            case .photo:
                PhotoBackgroundView(
                    fileName: background.photoFileName,
                    stagedData: stagedPhotoData,
                    stagedID: stagedPhotoID,
                    dim: background.photoDim,
                    blur: background.photoBlur
                )
            }
        }
    }
}

/// Full-bleed photo with a dim scrim and optional blur, plus gentle top and
/// bottom vignettes so the thread's glass chrome stays readable.
struct PhotoBackgroundView: View {
    let fileName: String?
    let stagedData: Data?
    let stagedID: UUID?
    let dim: Double
    let blur: Double

    @State private var image: UIImage?

    private var loadKey: String {
        if let stagedID, stagedData != nil {
            return "staged-\(stagedID.uuidString)"
        }
        return "file-\(fileName ?? "none")"
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.12, green: 0.14, blue: 0.19),
                                Color(red: 0.20, green: 0.22, blue: 0.28),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size.width, height: size.height)
                        .scaleEffect(blur > 0 ? 1 + min(blur * 0.009, 0.17) : 1)
                        .blur(radius: blur, opaque: true)
                        .frame(width: size.width, height: size.height)
                        .clipped()
                }

                Color.black.opacity(min(max(dim, 0), 1))

                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.24), location: 0),
                        .init(color: .clear, location: 0.16),
                        .init(color: .clear, location: 0.80),
                        .init(color: .black.opacity(0.22), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: size.width, height: size.height)
            .clipped()
        }
        .task(id: loadKey) {
            await load()
        }
        .accessibilityHidden(true)
    }

    @MainActor
    private func load() async {
        if let stagedData {
            let decoded = await Task.detached(priority: .userInitiated) {
                UIImage(data: stagedData)
            }.value
            guard !Task.isCancelled else { return }
            image = decoded
        } else if let fileName {
            let loaded = await BackgroundImageCache.shared.image(for: fileName)
            guard !Task.isCancelled else { return }
            image = loaded
        } else {
            image = nil
        }
    }
}
