import SwiftUI

/// Milestone 2: one thread. Record a memo, see it as a bubble, tap to play.
struct ThreadView: View {
    @StateObject private var model = ThreadModel()

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            memoList
        }
        .background(Color(.systemBackground))
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composer
        }
        .alert("Microphone Unavailable", isPresented: showingAlert) {
            Button("OK", role: .cancel) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }

    private var showingAlert: Binding<Bool> {
        Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 6) {
            Circle()
                .fill(Color.secondary.opacity(0.18))
                .frame(width: 58, height: 58)
                .overlay {
                    Text("S")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            Text("Someone")
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Someone")
    }

    // MARK: - Bubbles

    private var memoList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if model.memos.isEmpty {
                    emptyState
                } else {
                    LazyVStack(alignment: .trailing, spacing: 10) {
                        ForEach(model.memos) { memo in
                            MemoBubble(
                                memo: memo,
                                isPlaying: model.playingID == memo.id
                            ) {
                                model.togglePlayback(memo)
                            }
                            .id(memo.id)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 16)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.memos.count) { _, _ in
                guard let newest = model.memos.last else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(newest.id, anchor: .bottom)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text("Say it out loud.")
                .font(.title3.weight(.medium))
                .foregroundStyle(.secondary)
            Text("Tap the microphone and start talking.")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 160)
    }

    // MARK: - Composer

    private var composer: some View {
        HStack(spacing: 12) {
            if model.isRecording {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Palette.bubble)
                        .frame(width: 8, height: 8)
                    Text("Recording")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Palette.bubble)
                    Text(durationText(model.recordingElapsed))
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Recording, \(durationText(model.recordingElapsed))")
            } else {
                Text("Tap to record")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
            }

            Spacer(minLength: 0)

            Button {
                Task { await model.toggleRecording() }
            } label: {
                ZStack {
                    Circle()
                        .fill(Palette.bubble)
                        .frame(width: 46, height: 46)
                    Image(systemName: model.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Palette.onBubble)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isRecording ? "Stop recording" : "Record voice memo")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }
}

// MARK: - One bubble

struct MemoBubble: View {
    let memo: Memo
    let isPlaying: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 16)
                Text(durationText(memo.duration))
                    .font(.body.monospacedDigit())
                Text(memo.createdAt, style: .time)
                    .font(.caption2)
                    .opacity(0.8)
            }
            .foregroundStyle(Palette.onBubble)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Palette.bubble, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Playing voice memo" : "Voice memo")
        .accessibilityValue("\(durationText(memo.duration)), \(memo.createdAt.formatted(date: .omitted, time: .shortened))")
        .accessibilityHint(isPlaying ? "Double tap to stop" : "Double tap to play")
    }
}
