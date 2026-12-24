import Foundation

/// The in-progress recording marker, written when a recording starts and
/// cleared when it finishes or is cancelled. If the app is killed mid-recording,
/// the marker lets the next launch salvage the audio file.
struct RecordingMarker: Codable, Sendable {
    let contactID: UUID
    let fileName: String
    let startedAt: Date
}

enum RecordingJournal {
    static var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("recording-session.json")
    }

    static func save(_ marker: RecordingMarker) {
        guard let data = try? JSONEncoder().encode(marker) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func load() -> RecordingMarker? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(RecordingMarker.self, from: data)
    }

    static func clear() {
        try? FileManager.default.removeItem(at: url)
    }
}
