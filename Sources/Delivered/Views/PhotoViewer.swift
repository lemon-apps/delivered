import SwiftUI
import UIKit

struct PhotoViewerItem: Identifiable {
    let id: UUID
    let fileName: String
    let isGIF: Bool
}

/// Full-screen photo/GIF viewer with pinch-to-zoom, double-tap zoom and pan.
struct PhotoViewer: View {
    let fileName: String
    let isGIF: Bool

    @Environment(\.dismiss) private var dismiss
    @State private var image: UIImage?
    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            GeometryReader { geo in
                ZStack {
                    if let image {
                        AnimatedImageView(image: image, contentMode: .scaleAspectFit)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .scaleEffect(scale)
                            .offset(offset)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)

                        // Gestures sit on a plain SwiftUI layer instead of the
                        // non-interactive UIKit image view, so pinch, drag and
                        // double-tap are always delivered.
                        Color.clear
                            .frame(width: geo.size.width, height: geo.size.height)
                            .contentShape(Rectangle())
                            .gesture(magnifyGesture(image: image, in: geo.size))
                            .simultaneousGesture(dragGesture(image: image, in: geo.size))
                            .onTapGesture(count: 2) {
                                toggleZoom(image: image, in: geo.size)
                            }
                            .accessibilityElement()
                            .accessibilityLabel(isGIF ? "GIF" : "Photo")
                            .accessibilityHint("Pinch or double-tap to zoom")
                            .accessibilityAddTraits(.isImage)
                    } else {
                        ProgressView()
                            .tint(.white)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay {
                                Circle().strokeBorder(.white.opacity(0.2), lineWidth: 0.6)
                            }
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)

                Spacer()

                Text("Pinch or double-tap to zoom")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.bottom, 14)
                    .accessibilityHidden(true)
            }
        }
        .statusBarHidden(true)
        .task(id: fileName) {
            image = await ImageCache.shared.image(for: fileName)
        }
    }

    private func fittedSize(of image: UIImage, in size: CGSize) -> CGSize {
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return size }
        let fitScale = min(size.width / imageSize.width, size.height / imageSize.height)
        return CGSize(width: imageSize.width * fitScale, height: imageSize.height * fitScale)
    }

    private func clampedOffset(
        _ proposed: CGSize,
        image: UIImage,
        in size: CGSize,
        scale: CGFloat
    ) -> CGSize {
        let fitted = fittedSize(of: image, in: size)
        let maxX = max(0, (fitted.width * scale - size.width) / 2)
        let maxY = max(0, (fitted.height * scale - size.height) / 2)
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
    }

    private func magnifyGesture(image: UIImage, in size: CGSize) -> some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(max(baseScale * value.magnification, 1), 5)
                offset = clampedOffset(offset, image: image, in: size, scale: scale)
            }
            .onEnded { _ in
                baseScale = scale
                if scale <= 1.01 {
                    withAnimation(.snappy(duration: 0.25)) {
                        scale = 1
                        baseScale = 1
                        offset = .zero
                        baseOffset = .zero
                    }
                } else {
                    offset = clampedOffset(offset, image: image, in: size, scale: scale)
                    baseOffset = offset
                }
            }
    }

    private func dragGesture(image: UIImage, in size: CGSize) -> some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1 else { return }
                let proposed = CGSize(
                    width: baseOffset.width + value.translation.width,
                    height: baseOffset.height + value.translation.height
                )
                offset = clampedOffset(proposed, image: image, in: size, scale: scale)
            }
            .onEnded { _ in
                baseOffset = offset
            }
    }

    private func toggleZoom(image: UIImage, in size: CGSize) {
        withAnimation(.snappy(duration: 0.25)) {
            if scale > 1 {
                scale = 1
                baseScale = 1
                offset = .zero
                baseOffset = .zero
            } else {
                scale = 2.5
                baseScale = 2.5
                offset = .zero
                baseOffset = .zero
            }
        }
    }
}
