import AVFoundation
import Foundation
import os
import Speech

private let transcriptionLog = Logger(subsystem: "io.github.lemon-apps.delivered", category: "Transcription")

enum TranscriptionError: LocalizedError {
    case unavailable
    case unsupportedLanguage
    case emptyResult

    var errorDescription: String? {
        switch self {
        case .unavailable: return "On-device transcription isn’t available on this device."
        case .unsupportedLanguage: return "On-device transcription doesn’t support this language yet."
        case .emptyResult: return "No speech was recognized in this memo."
        }
    }
}

/// On-device speech-to-text using Apple's SpeechAnalyzer.
///
/// The audio file is read locally, processed by the `SpeechTranscriber` module
/// on this device, and only the text comes back. No server-based recognition
/// is used anywhere.
enum TranscriptionService {
    static func transcribe(fileURL: URL) async throws -> String {
        guard SpeechTranscriber.isAvailable else {
            transcriptionLog.error("SpeechTranscriber is not available")
            throw TranscriptionError.unavailable
        }
        let current = Locale.current
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: current) else {
            transcriptionLog.error("Unsupported locale: \(current.identifier, privacy: .public)")
            throw TranscriptionError.unsupportedLanguage
        }
        transcriptionLog.notice("Starting transcription; locale \(locale.identifier, privacy: .public), file \(fileURL.lastPathComponent, privacy: .public)")

        let transcriber = SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [],
            attributeOptions: []
        )

        // Apple's speech model for this language may need to be installed once.
        do {
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                transcriptionLog.notice("Installing speech assets")
                try await request.downloadAndInstall()
                transcriptionLog.notice("Speech assets installed")
            } else {
                transcriptionLog.notice("Speech assets already installed")
            }
        } catch {
            transcriptionLog.error("Asset installation failed: \(error.localizedDescription, privacy: .public)")
            throw error
        }

        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let audioURL = try await audioOnlyURL(for: fileURL)
        defer {
            if audioURL != fileURL { try? FileManager.default.removeItem(at: audioURL) }
        }
        let audioFile = try AVAudioFile(forReading: audioURL)

        // Start listening for results before feeding the file in.
        async let text = collectText(transcriber.results)

        do {
            if let lastSample = try await analyzer.analyzeSequence(from: audioFile) {
                try await analyzer.finalizeAndFinish(through: lastSample)
            } else {
                await analyzer.cancelAndFinishNow()
            }
        } catch {
            transcriptionLog.error("Analysis failed: \(error.localizedDescription, privacy: .public)")
            await analyzer.cancelAndFinishNow()
            throw error
        }

        let transcript = try await text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !transcript.isEmpty else {
            transcriptionLog.notice("Analysis finished with empty text")
            throw TranscriptionError.emptyResult
        }
        transcriptionLog.notice("Transcription finished: \(transcript, privacy: .public)")
        return transcript
    }

    /// SpeechAnalyzer reads audio files directly; for a video, first export its
    /// soundtrack to a temporary .m4a so the same transcription path works.
    private static func audioOnlyURL(for fileURL: URL) async throws -> URL {
        let ext = fileURL.pathExtension.lowercased()
        guard ["mov", "mp4", "m4v"].contains(ext) else { return fileURL }
        let asset = AVURLAsset(url: fileURL)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard !audioTracks.isEmpty else { throw TranscriptionError.emptyResult }
        let output = FileManager.default.temporaryDirectory
            .appendingPathComponent("delivered-transcription-\(UUID().uuidString).m4a")
        guard let exporter = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetAppleM4A
        ) else {
            throw TranscriptionError.unavailable
        }
        do {
            try await exporter.export(to: output, as: .m4a)
        } catch {
            try? FileManager.default.removeItem(at: output)
            throw error
        }
        return output
    }

    private static func collectText(_ results: SpeechTranscriber.Results) async throws -> String {
        var pieces: [String] = []
        for try await result in results {
            let piece = String(result.text.characters)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !piece.isEmpty {
                pieces.append(piece)
            }
        }
        return pieces.joined(separator: " ")
    }
}
