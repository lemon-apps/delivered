import AVFoundation
import Foundation

/// Joins voice memos into one .m4a, in the order given, with a short pause
/// of silence between clips.
@MainActor
enum AudioCombiner {
    static let pauseBetweenClips: TimeInterval = 0.5

    struct CombinedAudio {
        let fileName: String
        let duration: TimeInterval
    }

    enum CombineError: LocalizedError {
        case notEnoughMemos
        case unreadableAudio
        case exportFailed

        var errorDescription: String? {
            switch self {
            case .notEnoughMemos:
                return "Select at least two voice memos to combine."
            case .unreadableAudio:
                return "One of those voice memos couldn't be read."
            case .exportFailed:
                return "The combined memo couldn't be created."
            }
        }
    }

    static func combine(fileNames: [String]) async throws -> CombinedAudio {
        guard fileNames.count >= 2 else { throw CombineError.notEnoughMemos }
        try AudioFiles.prepareDirectory()

        let composition = AVMutableComposition()
        guard let audioTrack = composition.addMutableTrack(
            withMediaType: .audio,
            preferredTrackID: kCMPersistentTrackID_Invalid
        ) else {
            throw CombineError.exportFailed
        }

        let pause = CMTime(seconds: pauseBetweenClips, preferredTimescale: 600)
        var cursor = CMTime.zero

        for (index, fileName) in fileNames.enumerated() {
            let asset = AVURLAsset(url: AudioFiles.url(for: fileName))
            guard let sourceTrack = try await asset.loadTracks(withMediaType: .audio).first else {
                throw CombineError.unreadableAudio
            }
            let duration = try await asset.load(.duration)
            let seconds = CMTimeGetSeconds(duration)
            guard seconds.isFinite, seconds > 0 else { throw CombineError.unreadableAudio }

            if index > 0 {
                audioTrack.insertEmptyTimeRange(CMTimeRange(start: cursor, duration: pause))
                cursor = CMTimeAdd(cursor, pause)
            }
            try audioTrack.insertTimeRange(
                CMTimeRange(start: .zero, duration: duration),
                of: sourceTrack,
                at: cursor
            )
            cursor = CMTimeAdd(cursor, duration)
        }

        let fileName = AudioFiles.newFileName()
        let outputURL = AudioFiles.url(for: fileName)
        guard let exporter = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetAppleM4A
        ) else {
            throw CombineError.exportFailed
        }

        do {
            try await exporter.export(to: outputURL, as: .m4a)
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            throw CombineError.exportFailed
        }

        AudioFiles.protect(outputURL)
        return CombinedAudio(fileName: fileName, duration: CMTimeGetSeconds(cursor))
    }
}
