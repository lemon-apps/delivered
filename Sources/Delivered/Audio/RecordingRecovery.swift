import AVFoundation
import Foundation
import SwiftData

/// Recovers a recording that was in progress when the app was force-quit or
/// killed by the system, saving whatever audio can still be read as an
/// interrupted memo. Runs at launch before any thread is opened.
@MainActor
enum RecordingRecovery {
    static func recoverIfNeeded(in context: ModelContext) {
        guard let marker = RecordingJournal.load() else { return }
        defer { RecordingJournal.clear() }

        let url = AudioFiles.url(for: marker.fileName)
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        let contacts = (try? context.fetch(FetchDescriptor<Contact>())) ?? []
        guard let contact = contacts.first(where: { $0.id == marker.contactID }) else {
            try? FileManager.default.removeItem(at: url)
            return
        }

        AudioFiles.repairWAVIfNeeded(url)
        let duration = audioDuration(of: url)
        guard duration >= 0.3 else {
            try? FileManager.default.removeItem(at: url)
            return
        }

        AudioFiles.protect(url)
        let message = Message(
            audioFileName: marker.fileName,
            duration: duration,
            wasInterrupted: true,
            createdAt: Date(),
            contact: contact
        )
        context.insert(message)
        try? context.save()
    }

    private static func audioDuration(of url: URL) -> TimeInterval {
        if let player = try? AVAudioPlayer(contentsOf: url), player.duration > 0 {
            return player.duration
        }
        if let file = try? AVAudioFile(forReading: url), file.fileFormat.sampleRate > 0 {
            return Double(file.length) / file.fileFormat.sampleRate
        }
        return 0
    }
}
