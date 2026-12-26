import Foundation
import UIKit

/// Link preview thumbnail storage: Documents/LinkPreviews, protected like
/// every other local file in the app.
enum LinkPreviewFiles {
    static let maxSide: CGFloat = 1200

    static var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LinkPreviews", isDirectory: true)
    }

    static func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    static func newFileName() -> String {
        "\(UUID().uuidString).jpg"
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

    static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/")
            && !name.contains("\\") && !name.contains("..")
    }

    static func exists(_ fileName: String) -> Bool {
        guard isSafeFileName(fileName) else { return false }
        return FileManager.default.fileExists(atPath: url(for: fileName).path)
    }

    static func data(for fileName: String?) -> Data? {
        guard let fileName, isSafeFileName(fileName) else { return nil }
        return try? Data(contentsOf: url(for: fileName))
    }

    static func remove(_ fileName: String?) {
        guard let fileName, isSafeFileName(fileName) else { return }
        try? FileManager.default.removeItem(at: url(for: fileName))
    }

    /// Turns a downloaded OG image into a manageable JPEG, never upscaling.
    static func process(_ data: Data) -> Data? {
        guard let image = UIImage(data: data),
              let oriented = ImageFiles.dimensions(for: data) else { return nil }
        let width = CGFloat(oriented.width)
        let height = CGFloat(oriented.height)
        guard width > 0, height > 0 else { return nil }

        let scale = min(1, maxSide / max(width, height))
        let target = CGSize(
            width: max(1, (width * scale).rounded()),
            height: max(1, (height * scale).rounded())
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let rendered = renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return rendered.jpegData(compressionQuality: 0.82)
    }
}

/// Decoded preview thumbnails, reused while scrolling.
final class LinkPreviewImageCache: @unchecked Sendable {
    static let shared = LinkPreviewImageCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 40
    }

    func image(for fileName: String) async -> UIImage? {
        if let cached = cache.object(forKey: fileName as NSString) { return cached }
        let url = LinkPreviewFiles.url(for: fileName)
        let decoded: UIImage? = await Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: url) else { return nil }
            return UIImage(data: data)
        }.value
        if let decoded {
            cache.setObject(decoded, forKey: fileName as NSString)
        }
        return decoded
    }
}
