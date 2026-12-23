import AVFoundation
import Combine
import Foundation

/// Owns the voice memos on this one thread for now, plus the audio session,
/// the recorder and the player. Milestone 3 will hand the memo list over to
/// SwiftData; recording and playback stay here.
@MainActor
final class ThreadModel: ObservableObject {
    @Published private(set) var memos: [Memo] = []
    @Published private(set) var isRecording = false
    @Published private(set) var recordingElapsed: TimeInterval = 0
    @Published private(set) var playingID: UUID?
    @Published var alertMessage: String?

    private let session = AVAudioSession.sharedInstance()

    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var recordingTask: Task<Void, Never>?

    private var player: AVAudioPlayer?
    private var playbackTask: Task<Void, Never>?

    /// M4F = MPEG-4 AAC in an .m4a container: small files, plays everywhere.
    private let recordingSettings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
        AVSampleRateKey: 44_100.0,
        AVNumberOfChannelsKey: 1,
        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
    ]

    private var memosDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Memos", isDirectory: true)
    }

    // MARK: - Recording

    /// Tap once to start, tap again to finish. The new memo appears in the thread.
    func toggleRecording() async {
        if isRecording {
            stopRecording()
        } else {
            await startRecording()
        }
    }

    private func startRecording() async {
        guard !isRecording else { return }

        guard await hasMicrophoneAccess() else {
            alertMessage = "Microphone access is turned off. You can allow it in Settings → Privacy & Security → Microphone."
            return
        }

        stopPlayback()

        do {
            try FileManager.default.createDirectory(at: memosDirectory, withIntermediateDirectories: true)

            // Recording needs a session that both records and plays, out the speaker.
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            try session.setActive(true)

            let url = memosDirectory.appendingPathComponent("\(UUID().uuidString).m4a")
            let recorder = try AVAudioRecorder(url: url, settings: recordingSettings)
            guard recorder.record() else {
                alertMessage = "The recording could not start. Please try again."
                return
            }

            self.recorder = recorder
            recordingURL = url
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

        // Ignore an accidental double-tap that produced a fraction of a second.
        guard duration >= 0.3, let url else {
            if let url { try? FileManager.default.removeItem(at: url) }
            return
        }

        memos.append(Memo(url: url, duration: duration, createdAt: Date()))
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

    /// Tap a bubble to play it; tap again to stop.
    func togglePlayback(_ memo: Memo) {
        guard !isRecording else { return }

        if playingID == memo.id {
            stopPlayback()
            return
        }

        stopPlayback()

        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: memo.url)
            player.prepareToPlay()
            player.play()

            self.player = player
            playingID = memo.id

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

    private func stopPlayback() {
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
