import SwiftData
import SwiftUI

/// One thread: the conversation with a single contact.
/// Messages come from SwiftData, so they survive closing and reopening the app.
struct ThreadView: View {
    let contact: Contact
    let focusMessageID: UUID?

    @Environment(\.modelContext) private var context
    @StateObject private var model = ThreadModel()
    @Query private var messages: [Message]
    @State private var showingSettings = false
    @State private var pendingDelete: Message?
    @State private var draft = ""

    init(contact: Contact, focusMessageID: UUID? = nil) {
        self.contact = contact
        self.focusMessageID = focusMessageID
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
            .alert("Delivered", isPresented: showingAlert) {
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
                            bubble(for: message)
                                .padding(3)
                                .overlay {
                                    if message.id == focusMessageID {
                                        RoundedRectangle(cornerRadius: 21, style: .continuous)
                                            .stroke(Palette.bubble.opacity(0.55), lineWidth: 2)
                                    }
                                }
                                .id(message.id)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 16)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .task {
                model.transcribeMissing(in: messages, context: context)
                if let focusMessageID {
                    // From search: land on that memo, centred and expanded.
                    try? await Task.sleep(for: .milliseconds(180))
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(focusMessageID, anchor: .center)
                    }
                }
            }
            .onChange(of: messages.count) { _, _ in
                scrollToNewest(proxy)
            }
            .onChange(of: draft) { _, _ in
                // While the keyboard is up, keep the latest bubble in view.
                scrollToNewest(proxy, animated: false)
            }
            .alert(
                pendingDelete?.text == nil ? "Delete this memo?" : "Delete this message?",
                isPresented: deleteIsPresented,
                presenting: pendingDelete
            ) { message in
                Button("Delete", role: .destructive) {
                    delete(message)
                }
                Button("Cancel", role: .cancel) {}
            } message: { message in
                Text(deleteExplanation(for: message))
            }
        }
    }

    @ViewBuilder
    private func bubble(for message: Message) -> some View {
        if let text = message.text, !text.isEmpty {
            TextBubble(message: message, text: text) {
                pendingDelete = message
            }
        } else {
            VoiceBubble(
                message: message,
                isPlaying: model.isPlaying(message),
                isTranscribing: model.isTranscribing(message),
                initiallyExpanded: message.id == focusMessageID,
                onPlay: {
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
        }
    }

    private func scrollToNewest(_ proxy: ScrollViewProxy, animated: Bool = true) {
        guard let newest = messages.last else { return }
        if animated {
            withAnimation(.easeOut(duration: 0.2)) {
                proxy.scrollTo(newest.id, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(newest.id, anchor: .bottom)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text("Say it out loud.")
                .font(.title3.weight(.medium))
                .foregroundStyle(.secondary)
            Text("Tap the microphone or type a message.")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 160)
    }

    private func deleteExplanation(for message: Message) -> String {
        if message.text == nil {
            return "The recording and its transcript will be removed. This can’t be undone."
        }
        return "This message will be removed. This can’t be undone."
    }

    private func delete(_ message: Message) {
        if model.isPlaying(message) {
            model.stopPlayback()
        }
        Library.delete(message: message, in: context)
    }

    // MARK: - Composer

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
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
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Recording, \(durationText(model.recordingElapsed))")
            } else {
                TextField("Message", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        Color(.secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .frame(minHeight: 40)
                    .accessibilityLabel("Message")
            }

            if model.isRecording {
                circleButton(symbol: "stop.fill", label: "Stop recording") {
                    Task { await model.toggleRecording(for: contact, in: context) }
                }
            } else if canSend {
                circleButton(symbol: "arrow.up", label: "Send message") {
                    sendTypedMessage()
                }
            } else {
                circleButton(symbol: "mic.fill", label: "Record voice memo") {
                    Task { await model.toggleRecording(for: contact, in: context) }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.bar)
        .overlay(alignment: .top) { Divider() }
    }

    private func circleButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Palette.bubble)
                    .frame(width: 42, height: 42)
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Palette.onBubble)
            }
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func sendTypedMessage() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let message = Message(text: text, createdAt: Date(), contact: contact)
        context.insert(message)
        do {
            try context.save()
            draft = ""
        } catch {
            context.delete(message)
            model.alertMessage = "That message could not be saved: \(error.localizedDescription)"
        }
    }
}

// MARK: - Voice bubble

struct VoiceBubble: View {
    let message: Message
    let isPlaying: Bool
    let isTranscribing: Bool
    let onPlay: () -> Void
    let onDelete: () -> Void

    @State private var isExpanded: Bool

    init(
        message: Message,
        isPlaying: Bool,
        isTranscribing: Bool,
        initiallyExpanded: Bool = false,
        onPlay: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.message = message
        self.isPlaying = isPlaying
        self.isTranscribing = isTranscribing
        self.onPlay = onPlay
        self.onDelete = onDelete
        _isExpanded = State(initialValue: initiallyExpanded)
    }

    private var transcript: String? {
        guard let text = message.transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return text
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 0) {
                Button(action: onPlay) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPlaying ? "Pause voice memo" : "Play voice memo")
                .accessibilityValue(durationText(message.duration))

                // Tapping the rest of the bubble shows or hides the transcript.
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(durationText(message.duration))
                            .font(.body.monospacedDigit())
                        Text(message.createdAt, style: .time)
                            .font(.caption2)
                            .opacity(0.8)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.semibold))
                            .rotationEffect(.degrees(isExpanded ? 180 : 0))
                            .opacity(0.85)
                    }
                    .frame(height: 40)
                    .padding(.trailing, 14)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Transcript")
                .accessibilityValue(isExpanded ? "Shown" : "Hidden")
                .accessibilityHint("Double tap to show or hide the transcript")
            }
            .foregroundStyle(Palette.onBubble)
            .background(Palette.bubble, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contextMenu {
                Button(role: .destructive, action: onDelete) {
                    Label("Delete Memo", systemImage: "trash")
                }
            }

            if isExpanded {
                transcriptPanel
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    @ViewBuilder
    private var transcriptPanel: some View {
        Group {
            if let transcript {
                Text(transcript)
                    .foregroundStyle(.primary)
            } else if isTranscribing {
                Text("Transcribing…")
                    .foregroundStyle(.secondary)
            } else {
                Text("No transcript yet.")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Palette.bubble.opacity(0.14),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
    }
}

// MARK: - Typed bubble

struct TextBubble: View {
    let message: Message
    let text: String
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(text)
                .font(.body)
                .foregroundStyle(Palette.onBubble)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Text(message.createdAt, style: .time)
                .font(.caption2)
                .foregroundStyle(Palette.onBubble.opacity(0.75))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Palette.bubble, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("Delete Message", systemImage: "trash")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Message")
        .accessibilityValue("\(text), \(message.createdAt.formatted(date: .omitted, time: .shortened))")
        .accessibilityAddTraits(.isStaticText)
    }
}
