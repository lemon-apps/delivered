import Foundation
import ImageIO
import UIKit

/// Where photo and GIF attachments live, plus decoding for display.
///
/// Files sit in Documents/Images beside voice memos in Documents/Memos.
/// Photos are downscaled to a sensible size; GIFs keep every frame so they
/// stay animated.
enum ImageFiles {
    static let maxSide: CGFloat = 2048
    static let thumbnailSide: CGFloat = 180

    struct Processed: Sendable {
        let data: Data
        let thumbnail: Data?
        let fileExtension: String
        let width: Int
        let height: Int
        let isGIF: Bool
    }

    static var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Images", isDirectory: true)
    }

    static func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    static func newFileName(extension ext: String) -> String {
        "\(UUID().uuidString).\(ext)"
    }

    static func isGIF(fileName: String) -> Bool {
        fileName.lowercased().hasSuffix(".gif")
    }

    static func fileExtension(for fileName: String) -> String {
        let ext = (fileName as NSString).pathExtension.lowercased()
        return ext.isEmpty ? "jpg" : ext
    }

    static func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    static func protect(_ url: URL) {
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.completeUnlessOpen],
            ofItemAtPath: url.path
        )
    }

    static func remove(_ fileName: String) {
        try? FileManager.default.removeItem(at: url(for: fileName))
    }

    // MARK: - Preparing a picked image

    /// Turns picked image data into what we store: animated GIF bytes kept as-is,
    /// still images downscaled and re-encoded (PNG when transparent, JPEG otherwise).
    static func process(data: Data) -> Processed? {
        guard !data.isEmpty else { return nil }

        if isGIFData(data) {
            guard let size = dimensions(for: data), size.width > 0, size.height > 0 else { return nil }
            let thumbnail = makeThumbnail(from: data)
            return Processed(
                data: data,
                thumbnail: thumbnail,
                fileExtension: "gif",
                width: size.width,
                height: size.height,
                isGIF: true
            )
        }

        guard let image = UIImage(data: data),
              let oriented = dimensions(for: data) else { return nil }
        let orientedWidth = CGFloat(oriented.width)
        let orientedHeight = CGFloat(oriented.height)
        guard orientedWidth > 0, orientedHeight > 0 else { return nil }

        // Read the EXIF orientation from the data rather than trusting
        // `UIImage.size`: camera photos can be stored sideways, and `draw(in:)`
        // rotates them to fit the target, so the target must be the upright size.
        let scale = min(1, maxSide / max(orientedWidth, orientedHeight))
        let target = CGSize(
            width: max(1, (orientedWidth * scale).rounded()),
            height: max(1, (orientedHeight * scale).rounded())
        )

        let keepAlpha = data.starts(with: [0x89, 0x50, 0x4E, 0x47]) && hasAlpha(image)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = !keepAlpha
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }

        let encoded: Data?
        let ext: String
        if keepAlpha {
            encoded = rendered.pngData()
            ext = "png"
        } else {
            encoded = rendered.jpegData(compressionQuality: 0.86)
            ext = "jpg"
        }
        guard let encoded else { return nil }

        return Processed(
            data: encoded,
            thumbnail: makeThumbnail(from: encoded),
            fileExtension: ext,
            width: Int(target.width),
            height: Int(target.height),
            isGIF: false
        )
    }

    /// Reads pixel dimensions, taking EXIF orientation into account so landscape
    /// photos don't arrive sideways.
    static func dimensions(for data: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let rawWidth = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let rawHeight = properties[kCGImagePropertyPixelHeight] as? NSNumber else {
            if let image = UIImage(data: data) {
                // UIImage.size already follows the image's display orientation.
                return (Int(image.size.width), Int(image.size.height))
            }
            return nil
        }

        let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        let width = rawWidth.intValue
        let height = rawHeight.intValue
        if (5...8).contains(orientation) {
            return (height, width)
        }
        return (width, height)
    }

    static func isGIFData(_ data: Data) -> Bool {
        data.starts(with: Data("GIF87a".utf8)) || data.starts(with: Data("GIF89a".utf8))
    }

    // MARK: - Display decoding

    /// Decodes stored image data for display. Animated GIFs become a single
    /// animated `UIImage` that repeats every frame.
    nonisolated static func decodeDisplayImage(data: Data, isGIF: Bool) -> UIImage? {
        if isGIF {
            return animatedImage(from: data)
        }
        return UIImage(data: data)
    }

    nonisolated private static func animatedImage(from data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else { return UIImage(data: data) }

        var frames: [UIImage] = []
        var totalDuration: Double = 0
        for index in 0..<count {
            guard let cgImage = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            let delay = frameDelay(source: source, index: index)
            totalDuration += delay
            frames.append(UIImage(cgImage: cgImage))
        }
        guard !frames.isEmpty else { return UIImage(data: data) }
        return UIImage.animatedImage(with: frames, duration: max(totalDuration, 0.1))
    }

    private static func frameDelay(source: CGImageSource, index: Int) -> Double {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let gif = properties[kCGImagePropertyGIFDictionary] as? [CFString: Any] else {
            return 0.1
        }
        let unclamped = (gif[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue
        let clamped = (gif[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue
        let delay = unclamped ?? clamped ?? 0.1
        return delay > 0.01 ? delay : 0.1
    }

    // MARK: - Helpers

    private static func hasAlpha(_ image: UIImage) -> Bool {
        guard let cgImage = image.cgImage else { return false }
        switch cgImage.alphaInfo {
        case .first, .last, .premultipliedFirst, .premultipliedLast, .alphaOnly:
            return true
        default:
            return false
        }
    }

    private static func makeThumbnail(from data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: thumbnailSide,
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.8)
    }
}

/// One decoded image per attachment, reused across scrolling and re-renders.
final class ImageCache: @unchecked Sendable {
    static let shared = ImageCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 80
    }

    func cached(_ fileName: String) -> UIImage? {
        cache.object(forKey: fileName as NSString)
    }

    func image(for fileName: String) async -> UIImage? {
        if let cached = cached(fileName) { return cached }

        let url = ImageFiles.url(for: fileName)
        let isGIF = ImageFiles.isGIF(fileName: fileName)
        let decoded: UIImage? = await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: url) else { return nil }
            return ImageFiles.decodeDisplayImage(data: data, isGIF: isGIF)
        }.value

        if let decoded {
            cache.setObject(decoded, forKey: fileName as NSString)
        }
        return decoded
    }
}
