import Foundation
import UIKit

/// Storage for custom photo backgrounds: Documents/Backgrounds, protected
/// like every other local file in the app.
enum BackgroundFiles {
    /// Enough pixels for a 6.9-inch iPhone at 3x without keeping a 48MP original.
    static let maxSide: CGFloat = 2400

    static var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Backgrounds", isDirectory: true)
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

    static func exists(_ fileName: String) -> Bool {
        guard isSafeFileName(fileName) else { return false }
        return FileManager.default.fileExists(atPath: url(for: fileName).path)
    }

    static func remove(_ fileName: String?) {
        guard let fileName, isSafeFileName(fileName) else { return }
        try? FileManager.default.removeItem(at: url(for: fileName))
    }

    static func data(for fileName: String?) -> Data? {
        guard let fileName, isSafeFileName(fileName) else { return nil }
        return try? Data(contentsOf: url(for: fileName))
    }

    static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/")
            && !name.contains("\\") && !name.contains("..")
    }

    /// Makes a picked photo upright (honouring EXIF orientation), gently caps
    /// its size, and re-encodes it as JPEG.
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
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return rendered.jpegData(compressionQuality: 0.84)
    }
}

/// A small cache for full-screen background photos, keyed by file name.
final class BackgroundImageCache: @unchecked Sendable {
    static let shared = BackgroundImageCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 8
    }

    func cached(_ fileName: String) -> UIImage? {
        cache.object(forKey: fileName as NSString)
    }

    func image(for fileName: String) async -> UIImage? {
        if let cached = cached(fileName) { return cached }
        let url = BackgroundFiles.url(for: fileName)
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
