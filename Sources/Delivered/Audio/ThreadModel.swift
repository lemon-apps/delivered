import AVFoundation
import Combine
import Foundation
import os
import SwiftData
import UIKit

private let transcriptionFailureLog = Logger(subsystem: "io.github.lemon-apps.delivered", category: "Transcription")

/// Owns the audio session, the recorder and the player for a thread.
/// When a recording finishes, a `Message` is inserted into SwiftData and the
/// audio file stays in Documents/Memos.
@MainActor
final class ThreadModel: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var recordingElapsed: TimeInterval = 0
    @Published private(set) var recordingLevels: [Double] = []
    @Published private(set) var playingID: UUID?
    @Published private(set) var isPaused = false
    @Published private(set) var playbackProgress: Double = 0
    @Published private(set) var transcribingIDs: Set<UUID> = []
    @Published private(set) var noAudioDetectedIDs: Set<UUID> = []
    @Published var alertMessage: String?

    private let session = AVAudioSession.sharedInstance()

    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var recordingTask: Task<Void, Never>?
    private var pendingContact: Contact?
    private var pendingContext: ModelContext?

    private var player: AVAudioPlayer?
    private var playbackTask: Task<Void, Never>?

    private var transcriptionTasks: [UUID: Task<Void, Never>] = [:]
    private var failedTranscriptions: Set<UUID> = []

    /// Linear PCM in a .wav container: larger than AAC, but even an
    /// interrupted or killed recording can be repaired from the raw samples.
    private let recordingSettings: [String: Any] = [
        AVFormatIDKey: Int(kAudioFormatLinearPCM),
        AVSampleRateKey: 44_100.0,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
        AVLinearPCMIsNonInterleaved: false,
    ]

    // MARK: - Recording

    /// Tap once to start, tap again to finish. The new memo appears in the thread.
    func toggleRecording(for contact: Contact, in context: ModelContext) async {
        if isRecording {
            finishRecording(interrupted: false)
        } else {
            await startRecording(for: contact, in: context)
        }
    }

    /// A call, Siri, locking, backgrounding or termination interrupted us:
    /// keep whatever was recorded and mark it as interrupted.
    func interruptRecordingIfNeeded() {
        guard isRecording else { return }
        finishRecording(interrupted: true)
    }

    /// The person tapped cancel: throw the recording away.
    func cancelRecording() {
        guard isRecording else { return }
        recordingTask?.cancel()
        recordingTask = nil

        recorder?.stop()
        recorder = nil
        let url = recordingURL
        recordingURL = nil
        isRecording = false
        setIdleTimerDisabled(false)
        recordingElapsed = 0
        recordingLevels = []

        pendingContact = nil
        pendingContext = nil
        RecordingJournal.clear()

        if let url {
            try? FileManager.default.removeItem(at: url)
        }
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startRecording(for contact: Contact, in context: ModelContext) async {
        guard !isRecording else { return }

        guard await hasMicrophoneAccess() else {
            alertMessage = "Microphone access is turned off. You can allow it in Settings → Privacy & Security → Microphone."
            return
        }

        stopPlayback()

        // Show the recording pill right away and let the UI draw it while the
        // audio session warms up, instead of blocking the first frame.
        isRecording = true
        recordingElapsed = 0
        recordingLevels = []
        await Task.yield()
        guard isRecording else { return }

        do {
            try AudioFiles.prepareDirectory()

            // Recording needs a session that both records and plays, out the speaker.
            // Allow Bluetooth HFP so AirPods and other headsets can provide the mic.
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetoothHFP]
            )
            try session.setActive(true)
            preferBluetoothInput()

            let url = AudioFiles.url(for: AudioFiles.newRecordingFileName())
            let recorder = try AVAudioRecorder(url: url, settings: recordingSettings)
            recorder.isMeteringEnabled = true
            guard recorder.record() else {
                isRecording = false
                setIdleTimerDisabled(false)
                recordingElapsed = 0
                recordingLevels = []
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
                alertMessage = "The recording could not start. Please try again."
                return
            }

            self.recorder = recorder
            setIdleTimerDisabled(true)
            recordingURL = url
            pendingContact = contact
            pendingContext = context
            RecordingJournal.save(RecordingMarker(
                contactID: contact.id,
                fileName: url.lastPathComponent,
                startedAt: Date()
            ))

            recordingTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(70))
                    guard let self, self.isRecording, let recorder = self.recorder else { break }
                    self.recordingElapsed = recorder.currentTime
                    recorder.updateMeters()
                    let power = Double(recorder.averagePower(forChannel: 0))
                    let level = max(0, min(1, (power + 60) / 60))
                    self.recordingLevels.append(level)
                    if self.recordingLevels.count > 48 {
                        self.recordingLevels.removeFirst(self.recordingLevels.count - 48)
                    }
                }
            }
        } catch {
            isRecording = false
            setIdleTimerDisabled(false)
            recordingElapsed = 0
            recordingLevels = []
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            alertMessage = "The recording could not start: \(error.localizedDescription)"
        }
    }

    /// Keep the AirPods (or other Bluetooth headset) mic when one is connected;
    /// otherwise let the session use its normal route.
    private func preferBluetoothInput() {
        let inputs = session.availableInputs ?? []
        if let bluetooth = inputs.first(where: { $0.portType == .bluetoothHFP }) {
            try? session.setPreferredInput(bluetooth)
        } else {
            try? session.setPreferredInput(nil)
        }
    }

    /// Keep the screen from auto-locking while a memo is being recorded, so
    /// the recording isn't interrupted by the phone going to sleep.
    private func setIdleTimerDisabled(_ disabled: Bool) {
        if UIApplication.shared.isIdleTimerDisabled != disabled {
            UIApplication.shared.isIdleTimerDisabled = disabled
        }
    }

    private func finishRecording(interrupted: Bool) {
        recordingTask?.cancel()
        recordingTask = nil
        setIdleTimerDisabled(false)

        guard let recorder else {
            // Recording was cancelled/interrupted while still starting up.
            isRecording = false
            recordingElapsed = 0
            recordingLevels = []
            pendingContact = nil
            pendingContext = nil
            RecordingJournal.clear()
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            return
        }
        let duration = max(recorder.currentTime, recordingElapsed)
        recorder.stop()
        self.recorder = nil

        let url = recordingURL
        recordingURL = nil
        isRecording = false
        recordingElapsed = 0
        recordingLevels = []

        try? session.setActive(false, options: .notifyOthersOnDeactivation)

        let contact = pendingContact
        let context = pendingContext
        pendingContact = nil
        pendingContext = nil

        // Ignore an accidental tap that produced a fraction of a second.
        guard duration >= 0.3, let url else {
            if let url { try? FileManager.default.removeItem(at: url) }
            RecordingJournal.clear()
            return
        }

        AudioFiles.repairWAVIfNeeded(url)
        AudioFiles.protect(url)
        RecordingJournal.clear()

        guard let contact, let context else { return }
        let message = Message(
            audioFileName: url.lastPathComponent,
            duration: duration,
            wasInterrupted: interrupted,
            createdAt: Date(),
            contact: contact
        )
        context.insert(message)
        do {
            try context.save()
            startTranscription(for: message, in: context)
        } catch {
            alertMessage = "The memo was recorded, but could not be saved to your library: \(error.localizedDescription)"
        }
    }

    // MARK: - Transcription

    func isTranscribing(_ message: Message) -> Bool {
        transcribingIDs.contains(message.id)
    }

    func didDetectNoAudio(_ message: Message) -> Bool {
        noAudioDetectedIDs.contains(message.id)
    }

    /// Catches anything without a transcript: restored exports, memos saved
    /// before this feature existed, or earlier failures.
    func transcribeMissing(in messages: [Message], context: ModelContext) {
        for message in messages where (message.audioFileName != nil || message.videoFileName != nil)
            && message.transcript == nil {
            startTranscription(for: message, in: context)
        }
    }

    /// Start on-device transcription for a memo created by combining others.
    func transcribeNewMessage(_ message: Message, in context: ModelContext) {
        startTranscription(for: message, in: context)
    }

    private func startTranscription(for message: Message, in context: ModelContext) {
        let messageID = message.id
        let url: URL?
        if let fileName = message.audioFileName {
            url = AudioFiles.url(for: fileName)
        } else if let fileName = message.videoFileName {
            url = VideoFiles.url(for: fileName)
        } else {
            url = nil
        }
        guard let url,
              message.transcript == nil,
              !transcribingIDs.contains(messageID),
              !failedTranscriptions.contains(messageID),
              !noAudioDetectedIDs.contains(messageID),
              transcriptionTasks[messageID] == nil else {
            return
        }

        transcribingIDs.insert(messageID)

        transcriptionTasks[messageID] = Task { [weak self, weak message] in
            do {
                let text = try await TranscriptionService.transcribe(fileURL: url)
                if let message {
                    message.transcript = text
                    try? context.save()
                }
            } catch {
                if let transcriptionError = error as? TranscriptionError,
                   case .emptyResult = transcriptionError {
                    self?.noAudioDetectedIDs.insert(messageID)
                } else {
                    self?.failedTranscriptions.insert(messageID)
                }
                transcriptionFailureLog.error("Transcription failed for \(messageID.uuidString, privacy: .public): \(String(describing: error), privacy: .public)")
            }
            self?.transcribingIDs.remove(messageID)
            self?.transcriptionTasks[messageID] = nil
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

    /// Tap the play button: start, pause or resume.
    func togglePlayback(id: UUID, url: URL) {
        guard !isRecording else { return }

        if playingID == id {
            guard let player else { return }
            if isPaused {
                player.play()
                isPaused = false
            } else {
                player.pause()
                isPaused = true
            }
            return
        }

        startPlayback(id: id, url: url, startProgress: 0)
    }

    /// Drag or tap the waveform to scrub. Starts playback if this memo isn't
    /// the active one yet; otherwise keeps the current play/pause state.
    func seekPlayback(id: UUID, url: URL, progress: Double) {
        guard !isRecording else { return }
        let clamped = min(max(progress, 0), 1)

        if playingID == id, let player {
            if player.duration > 0 {
                player.currentTime = clamped * player.duration
            }
            playbackProgress = clamped
        } else {
            startPlayback(id: id, url: url, startProgress: clamped)
        }
    }

    private func startPlayback(id: UUID, url: URL, startProgress: Double) {
        stopPlayback()

        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)

            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            if startProgress > 0, player.duration > 0 {
                player.currentTime = min(player.duration, startProgress * player.duration)
            }
            player.play()

            self.player = player
            playingID = id
            isPaused = false
            playbackProgress = min(max(startProgress, 0), 1)

            playbackTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(50))
                    guard let self, let player = self.player, self.playingID == id else { break }
                    if self.isPaused { continue }
                    if player.duration > 0 {
                        self.playbackProgress = min(max(player.currentTime / player.duration, 0), 1)
                    }
                    if !player.isPlaying {
                        self.finishPlayback()
                        break
                    }
                }
            }
        } catch {
            alertMessage = "This memo’s audio couldn’t be played. It may not have finished saving when the recording was interrupted."
        }
    }

    /// True while audio is actively playing (not paused).
    func isPlaying(_ message: Message) -> Bool {
        playingID == message.id && !isPaused
    }

    /// True while this message is the loaded player (playing or paused).
    func isActive(_ message: Message) -> Bool {
        playingID == message.id
    }

    /// 0...1 for this message if it's the active player, otherwise 0.
    func progress(for message: Message) -> Double {
        playingID == message.id ? playbackProgress : 0
    }

    /// Stops playback immediately and resets the player.
    func stopPlayback() {
        playbackTask?.cancel()
        playbackTask = nil
        player?.stop()
        player = nil
        playingID = nil
        isPaused = false
        playbackProgress = 0
        if !isRecording {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func finishPlayback() {
        playbackTask?.cancel()
        playbackTask = nil
        player = nil
        playingID = nil
        isPaused = false
        playbackProgress = 0
        if !isRecording {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
