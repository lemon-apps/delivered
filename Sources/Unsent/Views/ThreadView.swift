import SwiftData
import SwiftUI

/// One thread: the conversation with a single contact.
/// Messages come from SwiftData, so they survive closing and reopening the app.
struct ThreadView: View {
    let contact: Contact

    @Environment(\.modelContext) private var context
    @StateObject private var model = ThreadModel()
    @Query private var messages: [Message]
    @State private var showingSettings = false
    @State private var pendingDelete: Message?

    init(contact: Contact) {
        self.contact = contact
        let contactID = contact.id
        _messages = Query(
            filter: #Predicate<Message> { $0.contact?.id == contactID },
            sort: [SortDescriptor(\Message.createdAt, order: .forward)]
        )
    }

    var body: some View {
        messageList
            .background(Color(.systemBackground))
            .navigationTitle(contact.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        ContactAvatar(contact: contact, size: 30)
                        Text(contact.name)
                            .font(.headline)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(contact.name)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                composer
            }
            .alert("Unsent", isPresented: showingAlert) {
                Button("OK", role: .cancel) { model.alertMessage = nil }
            } message: {
                Text(model.alertMessage ?? "")
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
    }

    private var showingAlert: Binding<Bool> {
        Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )
    }

    private var deleteIsPresented: Binding<Bool> {
        Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )
    }

    // MARK: - Bubbles

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if messages.isEmpty {
                    emptyState
                } else {
                    LazyVStack(alignment: .trailing, spacing: 10) {
                        ForEach(messages) { message in
                            MessageBubble(
                                message: message,
                                isPlaying: model.isPlaying(message),
                                onTap: {
                                    if let fileName = message.audioFileName {
                                        model.togglePlayback(
                                            id: message.id,
                                            url: AudioFiles.url(for: fileName)
                                        )
                                    }
                                },
                                onDelete: {
                                    pendingDelete = message
                                }
                            )
                            .id(message.id)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 16)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: messages.count) { _, _ in
                guard let newest = messages.last else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(newest.id, anchor: .bottom)
                }
            }
            .alert(
                "Delete this memo?",
                isPresented: deleteIsPresented,
                presenting: pendingDelete
            ) { message in
                Button("Delete", role: .destructive) {
                    delete(message)
                }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("The recording and its transcript will be removed. This can’t be undone.")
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

    private func delete(_ message: Message) {
        if model.isPlaying(message) {
            model.stopPlayback()
        }
        Library.delete(message: message, in: context)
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
                Task { await model.toggleRecording(for: contact, in: context) }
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

struct MessageBubble: View {
    let message: Message
    let isPlaying: Bool
    let onTap: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 16)
                Text(durationText(message.duration))
                    .font(.body.monospacedDigit())
                Text(message.createdAt, style: .time)
                    .font(.caption2)
                    .opacity(0.8)
            }
            .foregroundStyle(Palette.onBubble)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Palette.bubble, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("Delete Memo", systemImage: "trash")
            }
        }
        .accessibilityLabel(isPlaying ? "Playing voice memo" : "Voice memo")
        .accessibilityValue("\(durationText(message.duration)), \(message.createdAt.formatted(date: .omitted, time: .shortened))")
        .accessibilityHint(isPlaying ? "Double tap to stop" : "Double tap to play")
    }
}
