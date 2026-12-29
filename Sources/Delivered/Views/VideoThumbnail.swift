import SwiftUI
import UIKit

/// Loads a video's poster frame from disk and caches it.
struct VideoThumbnail: View {
    let fileName: String
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.secondary.opacity(0.14)
                Image(systemName: "video.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary.opacity(0.7))
            }
        }
        .task(id: fileName) {
            if let cached = VideoThumbnailCache.shared.cached(fileName) {
                image = cached
                return
            }
            image = await VideoThumbnailCache.shared.image(for: fileName)
        }
    }
}
