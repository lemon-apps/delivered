import AVFoundation
import Foundation
import UIKit

/// Where recorded videos live, plus importing camera clips and making poster frames.
///
/// Final videos sit in Documents/Videos. A clip chosen from the camera is first
/// copied to a temporary pending folder and only committed to Documents when sent.
enum VideoFiles {
    struct Processed: Sendable {
        let fileName: String
        let duration: TimeInterval
        let width: Int
        let height: Int
        let thumbnail: Data?
    }

    enum VideoFileError: LocalizedError {
        case unreadable
        case copyFailed

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "That video couldn’t be read."
            case .copyFailed:
                return "That video couldn’t be saved."
            }
        }
    }

    static var directory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Videos", isDirectory: true)
    }

    static var pendingDirectory: URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("DeliveredPendingVideos", isDirectory: true)
    }

    static func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    static func pendingURL(for fileName: String) -> URL {
        pendingDirectory.appendingPathComponent(fileName)
    }

    static func newFileName(extension ext: String = "mov") -> String {
        "\(UUID().uuidString).\(ext)"
    }

    static func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    static func preparePendingDirectory() throws {
        try FileManager.default.createDirectory(at: pendingDirectory, withIntermediateDirectories: true)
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

    static func removePending(_ fileName: String) {
        try? FileManager.default.removeItem(at: pendingURL(for: fileName))
    }

    /// Copies a camera recording into the temporary pending folder immediately,
    /// before the picker's temporary file can disappear.
    static func stagePending(from sourceURL: URL) throws -> String {
        try preparePendingDirectory()
        let sourceExt = sourceURL.pathExtension.lowercased()
        let ext = sourceExt.isEmpty ? "mov" : sourceExt
        let fileName = newFileName(extension: ext)
        let destination = pendingURL(for: fileName)
        do {
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            protect(destination)
            return fileName
        } catch {
            removePending(fileName)
            throw VideoFileError.copyFailed
        }
    }

    /// Reads the duration, dimensions and poster frame of a staged clip.
    static func inspectPending(fileName: String) async throws -> Processed {
        let asset = AVURLAsset(url: pendingURL(for: fileName))
        return try await inspect(asset: asset, fileName: fileName)
    }

    /// Copies a pending clip into Documents/Videos when its message is sent.
    /// The pending copy stays until the message is saved, so a failed save can retry.
    static func commitPending(_ fileName: String) throws {
        try prepareDirectory()
        let source = pendingURL(for: fileName)
        let destination = url(for: fileName)
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: source, to: destination)
        protect(destination)
    }

    static func inspectExisting(fileName: String) async -> (duration: TimeInterval, width: Int, height: Int)? {
        let asset = AVURLAsset(url: url(for: fileName))
        guard let processed = try? await inspect(asset: asset, fileName: fileName) else { return nil }
        return (processed.duration, processed.width, processed.height)
    }

    private static func inspect(asset: AVURLAsset, fileName: String) async throws -> Processed {
        let durationTime = try await asset.load(.duration)
        let duration = CMTimeGetSeconds(durationTime)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard let track = tracks.first, duration.isFinite, duration > 0 else {
            throw VideoFileError.unreadable
        }
        let natural = try await track.load(.naturalSize)
        let transform = try await track.load(.preferredTransform)
        let oriented = natural.applying(transform)
        let width = Int(abs(oriented.width).rounded())
        let height = Int(abs(oriented.height).rounded())
        guard width > 0, height > 0 else { throw VideoFileError.unreadable }
        let thumbnail = await posterJPEG(for: asset, duration: duration)
        return Processed(
            fileName: fileName,
            duration: duration,
            width: width,
            height: height,
            thumbnail: thumbnail
        )
    }

    /// A small JPEG poster frame for the pending tray and backups.
    static func posterJPEG(for asset: AVURLAsset, duration: TimeInterval) async -> Data? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 640)
        let requested = CMTime(seconds: min(0.3, max(0, duration * 0.1)), preferredTimescale: 600)
        let cgImage: CGImage? = await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: requested) { image, _, _ in
                continuation.resume(returning: image)
            }
        }
        guard let cgImage else { return nil }
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.82)
    }

    static func generateThumbnail(for fileName: String) async -> UIImage? {
        let asset = AVURLAsset(url: url(for: fileName))
        guard let durationTime = try? await asset.load(.duration) else { return nil }
        let duration = CMTimeGetSeconds(durationTime)
        guard duration.isFinite, duration > 0 else { return nil }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 640)
        let requested = CMTime(seconds: min(0.3, max(0, duration * 0.1)), preferredTimescale: 600)
        let cgImage: CGImage? = await withCheckedContinuation { continuation in
            generator.generateCGImageAsynchronously(for: requested) { image, _, _ in
                continuation.resume(returning: image)
            }
        }
        guard let cgImage else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// One decoded video poster per clip, reused across scrolling and re-renders.
final class VideoThumbnailCache: @unchecked Sendable {
    static let shared = VideoThumbnailCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 40
    }

    func cached(_ fileName: String) -> UIImage? {
        cache.object(forKey: fileName as NSString)
    }

    func image(for fileName: String) async -> UIImage? {
        if let cached = cached(fileName) { return cached }
        let generated = await VideoFiles.generateThumbnail(for: fileName)
        if let generated {
            cache.setObject(generated, forKey: fileName as NSString)
        }
        return generated
    }
}
