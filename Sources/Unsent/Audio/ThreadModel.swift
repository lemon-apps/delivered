import AVFoundation
import Combine
import Foundation
import SwiftData

/// Owns the audio session, the recorder and the player for a thread.
/// When a recording finishes, a `Message` is inserted into SwiftData and the
/// audio file stays in Documents/Memos.
@MainActor
final class ThreadModel: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var recordingElapsed: TimeInterval = 0
    @Published private(set) var playingID: UUID?
    @Published var alertMessage: String?

    private let session = AVAudioSession.sharedInstance()

    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var recordingTask: Task<Void, Never>?
    private var pendingContact: Contact?
    private var pendingContext: ModelContext?

    private var player: AVAudioPlayer?
    private var playbackTask: Task<Void, Never>?

    /// MPEG-4 AAC in an .m4a container: small files, play everywhere.
    private let recordingSettings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
        AVSampleRateKey: 44_100.0,
        AVNumberOfChannelsKey: 1,
        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
    ]

    // MARK: - Recording

    /// Tap once to start, tap again to finish. The new memo appears in the thread.
    func toggleRecording(for contact: Contact, in context: ModelContext) async {
        if isRecording {
            stopRecording()
        } else {
            await startRecording(for: contact, in: context)
        }
    }

    private func startRecording(for contact: Contact, in context: ModelContext) async {
        guard !isRecording else { return }

        guard await hasMicrophoneAccess() else {
            alertMessage = "Microphone access is turned off. You can allow it in Settings → Privacy & Security → Microphone."
            return
        }

        stopPlayback()

        do {
            try AudioFiles.prepareDirectory()

            // Recording needs a session that both records and plays, out the speaker.
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let url = AudioFiles.url(for: AudioFiles.newFileName())
            let recorder = try AVAudioRecorder(url: url, settings: recordingSettings)
            guard recorder.record() else {
                alertMessage = "The recording could not start. Please try again."
                return
            }

            self.recorder = recorder
            recordingURL = url
            pendingContact = contact
            pendingContext = context
            recordingElapsed = 0
            isRecording = true

            recordingTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(100))
                    guard let self, self.isRecording else { break }
                    self.recordingElapsed = self.recorder?.currentTime ?? 0
                }
            }
        } catch {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            alertMessage = "The recording could not start: \(error.localizedDescription)"
        }
    }

    private func stopRecording() {
        recordingTask?.cancel()
        recordingTask = nil

        guard let recorder else { return }
        let duration = recorder.currentTime
        recorder.stop()
        self.recorder = nil

        let url = recordingURL
        recordingURL = nil
        isRecording = false
        recordingElapsed = 0

        try? session.setActive(false, options: .notifyOthersOnDeactivation)

        let contact = pendingContact
        let context = pendingContext
        pendingContact = nil
        pendingContext = nil

        // Ignore an accidental double-tap that produced a fraction of a second.
        guard duration >= 0.3, let url else {
            if let url { try? FileManager.default.removeItem(at: url) }
            return
        }

        AudioFiles.protect(url)

        guard let contact, let context else { return }
        let message = Message(
            audioFileName: url.lastPathComponent,
            duration: duration,
            createdAt: Date(),
            contact: contact
        )
        context.insert(message)
        do {
            try context.save()
        } catch {
            alertMessage = "The memo was recorded, but could not be saved to your library: \(error.localizedDescription)"
        }
    }

    private func hasMicrophoneAccess() async -> Bool {
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            return true
        case .denied:
            return false
        case .undetermined:
            return await withCheckedContinuation { continuation in
                AVAudioApplication.requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        @unknown default:
            return false
        }
    }

    // MARK: - Playback

    /// Tap a message to play its audio; tap again to stop.
    func togglePlayback(id: UUID, url: URL) {
        guard !isRecording else { return }

        if playingID == id {
            stopPlayback()
            return
        }

        stopPlayback()

        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()

            self.player = player
            playingID = id

            playbackTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(100))
                    guard let self, let player = self.player else { break }
                    if !player.isPlaying {
                        self.finishPlayback()
                        break
                    }
                }
            }
        } catch {
            alertMessage = "This memo could not be played: \(error.localizedDescription)"
        }
    }

    func isPlaying(_ message: Message) -> Bool {
        playingID == message.id
    }

    /// Stops playback immediately, if anything is playing.
    func stopPlayback() {
        playbackTask?.cancel()
        playbackTask = nil
        player?.stop()
        player = nil
        playingID = nil
        if !isRecording {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func finishPlayback() {
        playbackTask?.cancel()
        playbackTask = nil
        player = nil
        playingID = nil
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
}
