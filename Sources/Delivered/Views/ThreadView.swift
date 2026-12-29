import AVFoundation
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// One thread: the conversation with a single contact.
/// Messages come from SwiftData, so they survive closing and reopening the app.
struct ThreadView: View {
    let contact: Contact
    let focusMessageID: UUID?

    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(CustomThemeStore.self) private var customThemeStore
    @AppStorage(LinkPreviewSettings.enabledKey) private var linkPreviewsEnabled = LinkPreviewSettings.defaultEnabled
    @StateObject private var model = ThreadModel()
    @Query private var messages: [Message]
    @State private var showingContactEditor = false
    @State private var pendingDelete: Message?
    @State private var viewingPhoto: PhotoViewerItem?
    @State private var viewingVideo: VideoViewerItem?
    @State private var reminderMessage: Message?
    @State private var draft = ""
    @FocusState private var composerFocused: Bool

    @State private var pendingAttachments: [PendingAttachment] = []
    @State private var processingCount = 0
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showPhotoPicker = false
    @State private var showFileImporter = false
    @State private var showCamera = false

    @State private var isSelecting = false
    @State private var selectedMessageIDs: Set<UUID> = []
    @State private var isConfirmingBulkDelete = false
    @State private var isCombining = false
    @State private var toastMessage: String?
    @State private var copyFeedbackTrigger = 0

    /// Each conversation wears its own theme; Glass (the iOS 26 look) when
    /// none has been chosen.
    private var theme: AppTheme {
        if let id = contact.themeID, let custom = customThemeStore.theme(id: id) {
            return custom
        }
        return AppTheme.theme(id: contact.themeID)
    }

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
            .background {
                ConversationBackdropView(theme: theme, scrimBoost: 0.04)
                    .ignoresSafeArea()
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(isSelecting)
            .toolbar {
                if isSelecting {
                    ToolbarItem(placement: .principal) {
                        selectionTitleView
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { exitSelection() }
                            .fontWeight(.semibold)
                            .foregroundStyle(.primary)
                            .tint(.primary)
                            .disabled(isCombining)
                    }
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isSelecting {
                    Color.clear.frame(height: 46)
                }
            }
            .overlay(alignment: .top) {
                if !isSelecting {
                    contactHeaderButton
                        .padding(.top, -54)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if isSelecting {
                    selectionBar
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    composerArea
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.28), value: isSelecting)
            .overlay(alignment: .bottom) {
                if let toastMessage {
                    Label(toastMessage, systemImage: "checkmark.circle.fill")
                        .themeFont(.subheadline, weight: .semibold)
                        .foregroundStyle(theme.textColor)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .glassEffect(.regular, in: .capsule)
                        .padding(.bottom, 84)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .sensoryFeedback(.success, trigger: copyFeedbackTrigger)
            .alert("Delivered", isPresented: showingAlert) {
                Button("OK", role: .cancel) { model.alertMessage = nil }
            } message: {
                Text(model.alertMessage ?? "")
            }
            .sheet(isPresented: $showingContactEditor) {
                ContactEditorView(contact: contact, systemColorScheme: systemColorScheme)
            }
            .photosPicker(
                isPresented: $showPhotoPicker,
                selection: $photoItems,
                maxSelectionCount: 5,
                selectionBehavior: .ordered,
                matching: .any(of: [.images, .videos]),
                preferredItemEncoding: .current,
                photoLibrary: .shared()
            )
            .onChange(of: photoItems) { _, items in
                loadPhotoItems(items)
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.image],
                allowsMultipleSelection: true
            ) { result in
                handleFileImport(result)
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { capture in
                    handleCameraCapture(capture)
                }
                .ignoresSafeArea()
            }
            .fullScreenCover(item: $viewingPhoto) { item in
                PhotoViewer(fileName: item.fileName, isGIF: item.isGIF)
            }
            .fullScreenCover(item: $viewingVideo) { item in
                VideoPlayerView(fileName: item.fileName)
            }
            .sheet(item: $reminderMessage) { message in
                ReminderSheet(
                    message: message,
                    contactName: contact.name,
                    onSet: { date in setReminder(for: message, at: date) },
                    onRemove: { removeReminder(for: message) }
                )
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active {
                    model.interruptRecordingIfNeeded()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notification in
                guard let info = notification.userInfo,
                      let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                      let type = AVAudioSession.InterruptionType(rawValue: raw),
                      type == .began else { return }
                model.interruptRecordingIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.mediaServicesWereResetNotification)) { _ in
                model.interruptRecordingIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willTerminateNotification)) { _ in
                model.interruptRecordingIfNeeded()
            }
            .onAppear {
                RecordingHaptics.shared.prepare()
            }
            .onDisappear {
                model.interruptRecordingIfNeeded()
                model.stopPlayback()
            }
            .environment(\.appTheme, theme)
            .environment(\.font, theme.fontChoice.font(.body))
            .environment(\.colorScheme, theme.preferredColorScheme ?? systemColorScheme)
            .tint(theme.isGlass ? Palette.bubble : theme.textColor)
    }

    private var showingAlert: Binding<Bool> {
        Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )
    }

    private var contactHeaderButton: some View {
        Button {
            showingContactEditor = true
        } label: {
            VStack(spacing: 2) {
                ContactAvatar(contact: contact, size: 66)

                HStack(spacing: 3) {
                    Text(contact.name)
                        .themeFont(.caption, weight: .semibold)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(theme.mutedTextColor)
                }
                .foregroundStyle(theme.textColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .glassEffect(.regular, in: .capsule)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Edit \(contact.name)")
        .accessibilityHint("Opens contact editor")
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
                        .containerRelativeFrame(.vertical)
                } else {
                    LazyVStack(alignment: .trailing, spacing: 10) {
                        ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                            if index == 0
                                || !Calendar.current.isDate(
                                    message.createdAt,
                                    inSameDayAs: messages[index - 1].createdAt
                                ) {
                                daySeparatorView(
                                    for: message.createdAt,
                                    topPadding: index == 0 ? 0 : 8
                                )
                            }

                            let selected = selectedMessageIDs.contains(message.id)
                            HStack(alignment: .top, spacing: 8) {
                                if isSelecting {
                                    selectionBadge(isSelected: selected)
                                        .padding(.top, 4)
                                        .transition(.scale.combined(with: .opacity))
                                }
                                Spacer(minLength: 0)
                                VStack(alignment: .trailing, spacing: 4) {
                                    bubble(for: message)
                                        .overlay {
                                            if !isSelecting, message.id == focusMessageID {
                                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                                    .stroke(theme.accentColor.opacity(0.6), lineWidth: 2)
                                            }
                                        }
                                    if !isSelecting,
                                       let reminderAt = message.reminderAt,
                                       reminderAt > Date() {
                                        reminderBadge(for: message, date: reminderAt)
                                    }
                                }
                                .allowsHitTesting(!isSelecting)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if isSelecting {
                                    toggleSelection(message.id)
                                }
                            }
                            .id(message.id)
                            .padding(3)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 16)
                }
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .task {
                model.transcribeMissing(in: messages, context: context)
                if let focusMessageID {
                    // From search: land on that memo, centred and expanded.
                    try? await Task.sleep(for: .milliseconds(180))
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(focusMessageID, anchor: .center)
                    }
                } else if !messages.isEmpty {
                    // Once layout (and any font/metrics) has settled, make sure
                    // the newest bubble — including a link preview card — is
                    // fully above the floating composer.
                    try? await Task.sleep(for: .milliseconds(450))
                    scrollToNewest(proxy)
                }
            }
            .onChange(of: messages.count) { _, _ in
                scrollToNewest(proxy)
            }
            .onChange(of: messages.map(\.linkPreviewData)) { _, _ in
                // A fetched link preview makes the newest bubble taller.
                scrollToNewest(proxy)
            }
            .onChange(of: draft) { _, _ in
                // While the keyboard is up, keep the latest bubble in view.
                scrollToNewest(proxy, animated: false)
            }
            .onChange(of: pendingAttachments.count) { _, _ in
                scrollToNewest(proxy)
            }
            .onChange(of: composerFocused) { _, focused in
                guard focused else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(120))
                    scrollToNewest(proxy)
                }
            }
            .alert(
                pendingDelete?.imageFileName != nil
                    ? (pendingDelete?.isGIF == true ? "Delete this GIF?" : "Delete this photo?")
                    : (pendingDelete?.audioFileName != nil ? "Delete this memo?" : "Delete this message?"),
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
        if let fileName = message.imageFileName {
            PhotoBubble(
                message: message,
                fileName: fileName,
                onTap: {
                    viewingPhoto = PhotoViewerItem(
                        id: message.id,
                        fileName: fileName,
                        isGIF: message.isGIF
                    )
                },
                onCopy: {
                    copyPhoto(message)
                },
                onRemind: {
                    reminderMessage = message
                },
                onSelect: {
                    enterSelection(selecting: message.id)
                },
                onDelete: {
                    pendingDelete = message
                }
            )
        } else if let text = message.text, !text.isEmpty, let todo = TodoList(text) {
            TodoBubble(
                message: message,
                todo: todo,
                linkPreview: message.linkPreview,
                onCopy: {
                    copyTextContent(of: message, confirmation: "Copied message")
                },
                onRemind: {
                    reminderMessage = message
                },
                onSelect: {
                    enterSelection(selecting: message.id)
                },
                onDelete: {
                    pendingDelete = message
                }
            )
        } else if let text = message.text, !text.isEmpty {
            TextBubble(
                message: message,
                text: text,
                linkPreview: message.linkPreview,
                onCopy: {
                    copyTextContent(of: message, confirmation: "Copied message")
                },
                onRemind: {
                    reminderMessage = message
                },
                onSelect: {
                    enterSelection(selecting: message.id)
                },
                onDelete: {
                    pendingDelete = message
                }
            )
        } else if let fileName = message.videoFileName {
            VideoBubble(
                message: message,
                fileName: fileName,
                isTranscribing: model.isTranscribing(message),
                noAudioDetected: model.didDetectNoAudio(message),
                onOpen: {
                    model.stopPlayback()
                    viewingVideo = VideoViewerItem(id: message.id, fileName: fileName)
                },
                onCopy: {
                    copyTextContent(
                        of: message,
                        confirmation: hasTranscript(message) ? "Copied transcript" : "Copied video"
                    )
                },
                onSelect: {
                    enterSelection(selecting: message.id)
                },
                onRemind: {
                    reminderMessage = message
                },
                onDelete: {
                    pendingDelete = message
                }
            )
        } else {
            VoiceBubble(
                message: message,
                isPlaying: model.isPlaying(message),
                isActive: model.isActive(message),
                progress: model.progress(for: message),
                isTranscribing: model.isTranscribing(message),
                noAudioDetected: model.didDetectNoAudio(message),
                onPlay: {
                    if let fileName = message.audioFileName {
                        model.togglePlayback(
                            id: message.id,
                            url: AudioFiles.url(for: fileName)
                        )
                    }
                },
                onSeek: { fraction in
                    if let fileName = message.audioFileName {
                        model.seekPlayback(
                            id: message.id,
                            url: AudioFiles.url(for: fileName),
                            progress: fraction
                        )
                    }
                },
                onCopy: {
                    copyTextContent(
                        of: message,
                        confirmation: hasTranscript(message) ? "Copied transcript" : "Copied memo"
                    )
                },
                onRemind: {
                    reminderMessage = message
                },
                onSelect: {
                    enterSelection(selecting: message.id)
                },
                onDelete: {
                    pendingDelete = message
                },
                floatsOverBackground: !theme.isGlass
            )
        }
    }

    private func reminderBadge(for message: Message, date: Date) -> some View {
        Button {
            reminderMessage = message
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "bell.fill")
                    .font(.system(size: 9, weight: .semibold))
                Text("Reminder · \(date.formatted(date: .abbreviated, time: .shortened))")
                    .themeFont(.caption2, weight: .semibold)
                    .lineLimit(1)
            }
            .foregroundStyle(theme.textColor)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .glassEffect(.regular, in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reminder set for \(date.formatted(date: .abbreviated, time: .shortened))")
        .accessibilityHint("Opens reminder options")
    }

    private func setReminder(for message: Message, at date: Date) {
        Task { @MainActor in
            do {
                try await ReminderScheduler.setReminder(
                    at: date,
                    for: message,
                    contactName: contact.name,
                    in: context
                )
                announceReminder("Reminder set for \(date.formatted(date: .abbreviated, time: .shortened))")
            } catch {
                model.alertMessage = error.localizedDescription
            }
        }
    }

    private func removeReminder(for message: Message) {
        Task { @MainActor in
            do {
                try await ReminderScheduler.removeReminder(for: message, in: context)
                showToast("Reminder removed")
            } catch {
                model.alertMessage = error.localizedDescription
            }
        }
    }

    private func announceReminder(_ confirmation: String) {
        copyFeedbackTrigger += 1
        UIAccessibility.post(notification: .announcement, argument: confirmation)
        showToast(confirmation)
    }

    private func hasTranscript(_ message: Message) -> Bool {
        guard let transcript = message.transcript?.trimmingCharacters(in: .whitespacesAndNewlines) else {
            return false
        }
        return !transcript.isEmpty
    }

    private func scrollToNewest(_ proxy: ScrollViewProxy, animated: Bool = true) {
        guard let newest = messages.last else { return }
        if animated {
            withAnimation(.snappy(duration: 0.28)) {
                proxy.scrollTo(newest.id, anchor: .bottom)
            }
        } else {
            proxy.scrollTo(newest.id, anchor: .bottom)
        }
    }

    private func daySeparatorText(for date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if calendar.component(.year, from: date) == calendar.component(.year, from: Date()) {
            return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        }
        return date.formatted(.dateTime.year().month(.abbreviated).day())
    }

    @ViewBuilder
    private var emptyState: some View {
        if theme.isGlass {
            emptyStateContent
                .padding(.horizontal, 32)
                .padding(.top, 160)
        } else {
            emptyStateContent
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 32)
                .padding(.top, 150)
        }
    }

    private var emptyStateContent: some View {
        VStack(spacing: 8) {
            Text("Say it out loud.")
                .themeFont(.title3, weight: .medium)
                .foregroundStyle(theme.isGlass ? Color.secondary : theme.textColor)
            Text("Record a voice memo, type a message, or add a photo.")
                .themeFont(.subheadline)
                .foregroundStyle(theme.isGlass ? Color.secondary.opacity(0.72) : theme.mutedTextColor)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var selectionTitleView: some View {
        if theme.isGlass {
            Text(selectionTitle)
                .themeFont(.headline)
                .lineLimit(1)
        } else {
            Text(selectionTitle)
                .themeFont(.subheadline, weight: .semibold)
                .foregroundStyle(theme.textColor)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .glassEffect(.regular, in: .capsule)
        }
    }

    @ViewBuilder
    private func daySeparatorView(for date: Date, topPadding: CGFloat) -> some View {
        let text = daySeparatorText(for: date)
        Group {
            if theme.isGlass {
                Text(text)
                    .themeFont(.caption, weight: .semibold)
                    .foregroundStyle(.secondary)
            } else {
                Text(text)
                    .themeFont(.caption, weight: .semibold)
                    .foregroundStyle(theme.textColor)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: .capsule)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, topPadding)
        .padding(.bottom, 2)
        .accessibilityAddTraits(.isHeader)
    }

    private func deleteExplanation(for message: Message) -> String {
        if message.imageFileName != nil {
            return "\(message.isGIF ? "This GIF" : "This photo") will be removed. This can’t be undone."
        }
        if message.audioFileName != nil {
            return "The recording and its transcript will be removed. This can’t be undone."
        }
        if message.videoFileName != nil {
            return "This video and its transcript will be removed. This can’t be undone."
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

    private var isProcessing: Bool { processingCount > 0 }

    private var canSend: Bool {
        guard !isProcessing else { return false }
        return !pendingAttachments.isEmpty
            || !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var composerArea: some View {
        GlassEffectContainer(spacing: 10) {
            VStack(spacing: 10) {
                if !pendingAttachments.isEmpty {
                    attachmentTrayRow
                }
                composerBar
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .animation(.snappy(duration: 0.28), value: model.isRecording)
        .animation(.snappy(duration: 0.28), value: pendingAttachments.count)
        .animation(.snappy(duration: 0.28), value: canSend)
        .animation(.snappy(duration: 0.28), value: isProcessing)
    }

    private var composerBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if model.isRecording {
                recordingPill
            } else {
                attachmentMenu
                messageField
            }
        }
    }

    private var attachmentTrayRow: some View {
        HStack {
            HStack(spacing: 8) {
                ForEach(pendingAttachments) { attachment in
                    pendingThumbnail(attachment)
                }
            }
            .padding(8)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            Spacer(minLength: 0)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func pendingThumbnail(_ attachment: PendingAttachment) -> some View {
        ZStack(alignment: .topTrailing) {
            PendingThumbnail(data: attachment.thumbnail)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .bottomLeading) {
                    if let badge = attachment.badgeText {
                        Text(badge)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(.black.opacity(0.55), in: Capsule())
                            .padding(4)
                    }
                }
                .overlay {
                    if attachment.isVideo {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    }
                }

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    if attachment.isVideo, let fileName = attachment.videoFileName {
                        VideoFiles.removePending(fileName)
                    }
                    pendingAttachments.removeAll { $0.id == attachment.id }
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(.black.opacity(0.68), in: Circle())
            }
            .buttonStyle(.plain)
            .offset(x: 5, y: -5)
            .accessibilityLabel("Remove attachment")
        }
    }

    private var attachmentMenu: some View {
        Menu {
            Button {
                showPhotoPicker = true
            } label: {
                Label("Photos", systemImage: "photo.on.rectangle")
            }

            if cameraIsAvailable {
                Button {
                    showCamera = true
                } label: {
                    Label("Camera", systemImage: "camera")
                }
            }

            Button {
                showFileImporter = true
            } label: {
                Label("Choose File", systemImage: "folder")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(theme.textColor)
                .frame(width: 42, height: 42)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel("Add attachment")
        .accessibilityHint("Add a photo, take a photo or video, or choose a file")
    }

    private var cameraIsAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    private var messageField: some View {
        HStack(alignment: .bottom, spacing: 0) {
            TextField(
                "Message",
                text: $draft,
                prompt: Text("Message").foregroundStyle(theme.isGlass ? Color.secondary : theme.mutedTextColor),
                axis: .vertical
            )
                .lineLimit(1...5)
                .textFieldStyle(.plain)
                .foregroundStyle(theme.textColor)
                .tint(theme.isGlass ? Palette.bubble : theme.textColor)
                .focused($composerFocused)
                .submitLabel(.return)
                .padding(.leading, 16)
                .padding(.trailing, 4)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                .accessibilityLabel("Message")

            fieldAccessory
        }
        .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
        .glassEffect(.regular, in: .capsule)
    }

    @ViewBuilder
    private var fieldAccessory: some View {
        if isProcessing {
            ProgressView()
                .frame(width: 42, height: 42)
                .accessibilityLabel("Preparing attachment")
        } else if canSend {
            Button {
                send()
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.bubbleForegroundColor)
                    .frame(width: 34, height: 34)
                    .background(theme.bubbleGradient, in: Circle())
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.26), lineWidth: 0.6)
                    }
                    .shadow(color: theme.accentDeepColor.opacity(0.28), radius: 4, y: 1)
                    .frame(width: 42, height: 42)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Send message")
            .transition(.scale.combined(with: .opacity))
        } else {
            HStack(spacing: 0) {
                if cameraIsAvailable {
                    Button {
                        showCamera = true
                    } label: {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(theme.isGlass ? Color(.secondaryLabel) : theme.textColor.opacity(0.9))
                            .frame(width: 40, height: 42)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Camera")
                    .accessibilityHint("Take a photo or record a video")
                }

                Button {
                    RecordingHaptics.shared.impact(intensity: 0.7)
                    Task { await model.toggleRecording(for: contact, in: context) }
                } label: {
                    VoiceMemoGlyph(color: theme.isGlass ? Color(.secondaryLabel) : theme.textColor.opacity(0.9))
                        .frame(width: 42, height: 42)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Record voice memo")
            }
            .transition(.scale.combined(with: .opacity))
        }
    }

    private var recordingPill: some View {
        HStack(spacing: 8) {
            Button {
                RecordingHaptics.shared.impact(intensity: 0.5)
                model.cancelRecording()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(theme.mutedTextColor)
                    .frame(width: 32, height: 32)
                    .background(theme.textColor.opacity(0.08), in: Circle())
                    .frame(width: 42, height: 42)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel recording")
            .accessibilityHint("Discards this voice memo")

            Circle()
                .fill(.red)
                .frame(width: 8, height: 8)
            Text("Recording")
                .themeFont(.subheadline, weight: .semibold)
                .foregroundStyle(theme.textColor)
            RecordingWaveform(levels: model.recordingLevels)
            Text(durationText(model.recordingElapsed))
                .themeFont(.subheadline).monospacedDigit()
                .foregroundStyle(theme.mutedTextColor)
            Spacer(minLength: 0)
            Button {
                RecordingHaptics.shared.impact(intensity: 0.7)
                Task { await model.toggleRecording(for: contact, in: context) }
            } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.red.gradient, in: Circle())
                    .overlay {
                        Circle().strokeBorder(.white.opacity(0.24), lineWidth: 0.6)
                    }
                    .shadow(color: Color.red.opacity(0.25), radius: 4, y: 1)
                    .frame(width: 42, height: 42)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Stop recording")
        }
        .padding(.leading, 2)
        .padding(.trailing, 2)
        .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
        .glassEffect(.regular, in: .capsule)
        .accessibilityAction(named: "Cancel recording") {
            RecordingHaptics.shared.impact(intensity: 0.5)
            model.cancelRecording()
        }
    }

    // MARK: - Selecting, copying and deleting

    private var selectedMessages: [Message] {
        messages.filter { selectedMessageIDs.contains($0.id) }
    }

    private var allSelected: Bool {
        !messages.isEmpty && selectedMessageIDs.count == messages.count
    }

    private var selectionTitle: String {
        selectedMessageIDs.isEmpty ? "Select Messages" : "\(selectedMessageIDs.count) Selected"
    }

    private func selectionBadge(isSelected: Bool) -> some View {
        ZStack {
            Circle()
                .fill(isSelected ? theme.accentColor : Color.clear)
            if !isSelected {
                Circle()
                    .strokeBorder(theme.mutedTextColor.opacity(0.6), lineWidth: 1.5)
            }
            if isSelected {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme.bubbleForegroundColor)
            }
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }

    private func enterSelection(selecting messageID: UUID? = nil) {
        composerFocused = false
        model.stopPlayback()
        pendingDelete = nil
        withAnimation(.snappy(duration: 0.28)) {
            if let messageID {
                selectedMessageIDs = [messageID]
            } else {
                selectedMessageIDs.removeAll()
            }
            isSelecting = true
        }
    }

    private func exitSelection() {
        withAnimation(.snappy(duration: 0.28)) {
            selectedMessageIDs.removeAll()
            isSelecting = false
        }
    }

    private func toggleSelection(_ id: UUID) {
        if selectedMessageIDs.contains(id) {
            selectedMessageIDs.remove(id)
        } else {
            selectedMessageIDs.insert(id)
        }
    }

    private func toggleSelectAll() {
        if allSelected {
            selectedMessageIDs.removeAll()
        } else {
            selectedMessageIDs = Set(messages.map(\.id))
        }
    }

    private func copySelected() {
        guard !isCombining else { return }
        let selected = selectedMessages
        guard !selected.isEmpty else { return }
        let parts = selected.compactMap(copyText(for:))
        guard !parts.isEmpty else { return }

        UIPasteboard.general.string = parts.joined(separator: "\n")
        copyFeedbackTrigger += 1
        let confirmation = parts.count == 1 ? "Copied 1 item" : "Copied \(parts.count) items"
        UIAccessibility.post(notification: .announcement, argument: confirmation)
        showToast(confirmation)
    }

    private func copyTextContent(of message: Message, confirmation: String = "Copied") {
        guard let text = copyText(for: message) else { return }
        UIPasteboard.general.string = text
        announceCopy(confirmation)
    }

    private func copyPhoto(_ message: Message) {
        guard let fileName = message.imageFileName else { return }
        Task { @MainActor in
            if message.isGIF,
               let data = try? Data(contentsOf: ImageFiles.url(for: fileName)) {
                UIPasteboard.general.setData(data, forPasteboardType: UTType.gif.identifier)
            } else if let image = await ImageCache.shared.image(for: fileName) {
                UIPasteboard.general.image = image
            } else {
                model.alertMessage = "That photo couldn’t be copied."
                return
            }
            let confirmation = message.isGIF ? "Copied GIF" : "Copied photo"
            announceCopy(confirmation)
        }
    }

    private func announceCopy(_ confirmation: String) {
        copyFeedbackTrigger += 1
        UIAccessibility.post(notification: .announcement, argument: confirmation)
        showToast(confirmation)
    }

    /// Text for a message when copying: typed text, or a voice memo's
    /// transcript. A memo without a transcript gets a short placeholder so
    /// the order and meaning of the selection stay clear.
    private func copyText(for message: Message) -> String? {
        if let text = message.text?.trimmingCharacters(in: .whitespacesAndNewlines),
           !text.isEmpty {
            return text
        }
        if let transcript = message.transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
           !transcript.isEmpty {
            return transcript
        }
        if message.imageFileName != nil {
            return message.isGIF ? "[GIF]" : "[Photo]"
        }
        if message.videoFileName != nil {
            return "[Video · \(durationText(message.duration)) — no transcript]"
        }
        if message.audioFileName != nil {
            let label = message.wasInterrupted ? "Interrupted voice memo" : "Voice memo"
            return "[\(label) · \(durationText(message.duration)) — no transcript]"
        }
        return nil
    }

    private func showToast(_ text: String) {
        withAnimation(.snappy(duration: 0.25)) {
            toastMessage = text
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            if toastMessage == text {
                withAnimation(.snappy(duration: 0.25)) {
                    toastMessage = nil
                }
            }
        }
    }

    private func deleteSelected() {
        guard !isCombining else { return }
        let selected = selectedMessages
        for message in selected {
            if model.isActive(message) {
                model.stopPlayback()
            }
            Library.delete(message: message, in: context)
        }
        exitSelection()
    }

    private var selectionBar: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    toggleSelectAll()
                } label: {
                    Image(systemName: allSelected ? "checkmark.circle.fill" : "checkmark.circle")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(theme.textColor)
                        .frame(width: 42, height: 42)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .disabled(isCombining)
                .opacity(isCombining ? 0.45 : 1)
                .accessibilityLabel(allSelected ? "Deselect all messages" : "Select all messages")

                Spacer(minLength: 0)

                Button {
                    combineSelected()
                } label: {
                    Text(isCombining ? "Combining…" : "Combine")
                        .themeFont(.subheadline, weight: .semibold)
                        .foregroundStyle(theme.bubbleForegroundColor)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(theme.accentColor).interactive(), in: .capsule)
                .disabled(selectedMessageIDs.count < 2 || isCombining)
                .opacity(selectedMessageIDs.count < 2 || isCombining ? 0.45 : 1)
                .accessibilityLabel("Combine selected messages")
                .accessibilityHint("Combines selected text messages or selected voice memos in order")

                Button {
                    copySelected()
                } label: {
                    Text(selectedMessageIDs.isEmpty ? "Copy" : "Copy \(selectedMessageIDs.count)")
                        .themeFont(.subheadline, weight: .semibold)
                        .foregroundStyle(theme.textColor)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .disabled(selectedMessageIDs.isEmpty || isCombining)
                .opacity(selectedMessageIDs.isEmpty || isCombining ? 0.45 : 1)
                .accessibilityLabel("Copy selected messages in order")

                Button {
                    isConfirmingBulkDelete = true
                } label: {
                    Text("Delete")
                        .themeFont(.subheadline, weight: .semibold)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.tint(.red).interactive(), in: .capsule)
                .disabled(selectedMessageIDs.isEmpty || isCombining)
                .opacity(selectedMessageIDs.isEmpty || isCombining ? 0.45 : 1)
                .accessibilityLabel("Delete selected messages")
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .alert(
            "Delete \(selectedMessageIDs.count) Selected \(selectedMessageIDs.count == 1 ? "Message" : "Messages")?",
            isPresented: $isConfirmingBulkDelete
        ) {
            Button("Delete", role: .destructive) { deleteSelected() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the selected recordings, transcripts, photos, and messages. This can’t be undone.")
        }
    }

    // MARK: - Combining

    private enum CombineKind {
        case text
        case voice
    }

    private var selectionCombineKind: CombineKind? {
        let selected = selectedMessages
        guard selected.count >= 2 else { return nil }
        let allText = selected.allSatisfy { message in
            guard message.audioFileName == nil, message.imageFileName == nil,
                  message.videoFileName == nil,
                  let text = message.text?.trimmingCharacters(in: .whitespacesAndNewlines) else {
                return false
            }
            return !text.isEmpty
        }
        if allText { return .text }
        let allVoice = selected.allSatisfy { message in
            message.audioFileName != nil && message.imageFileName == nil && message.videoFileName == nil
        }
        return allVoice ? .voice : nil
    }

    private func combineSelected() {
        guard !isCombining else { return }
        let selected = selectedMessages
        guard selected.count >= 2 else { return }
        if selected.contains(where: { $0.imageFileName != nil || $0.videoFileName != nil }) {
            model.alertMessage = "Photos and videos can’t be combined. Select text messages or voice memos."
            return
        }
        switch selectionCombineKind {
        case .text:
            combineTextMessages(selected)
        case .voice:
            combineVoiceMessages(selected)
        case nil:
            model.alertMessage = "Combine works on either text messages or voice memos, not both. Select one kind and try again."
        }
    }

    private func combineTextMessages(_ selected: [Message]) {
        let texts = selected.compactMap {
            $0.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty }
        guard texts.count == selected.count else { return }
        let combinedText = texts.joined(separator: "\n")
        let combined = Message(text: combinedText, createdAt: Date(), contact: contact)
        context.insert(combined)
        do {
            try context.save()
        } catch {
            context.delete(combined)
            model.alertMessage = "Those messages couldn’t be combined: \(error.localizedDescription)"
            return
        }
        for message in selected {
            Library.delete(message: message, in: context)
        }
        if linkPreviewsEnabled,
           let urlString = LinkPreviewExtractor.firstPreviewURLString(in: combinedText) {
            let messageID = combined.id
            Task { @MainActor in
                await LinkPreviewLoader.load(for: messageID, urlString: urlString, in: context)
            }
        }
        exitSelection()
        announceCombine("Combined \(selected.count) messages")
    }

    private func combineVoiceMessages(_ selected: [Message]) {
        let fileNames = selected.compactMap(\.audioFileName)
        guard fileNames.count == selected.count else { return }
        model.stopPlayback()
        isCombining = true
        Task { @MainActor in
            defer { isCombining = false }
            do {
                let result = try await AudioCombiner.combine(fileNames: fileNames)
                let combined = Message(
                    audioFileName: result.fileName,
                    duration: result.duration,
                    createdAt: Date(),
                    contact: contact
                )
                context.insert(combined)
                do {
                    try context.save()
                } catch {
                    context.delete(combined)
                    try? FileManager.default.removeItem(at: AudioFiles.url(for: result.fileName))
                    throw error
                }
                for message in selected {
                    Library.delete(message: message, in: context)
                }
                model.transcribeNewMessage(combined, in: context)
                exitSelection()
                announceCombine("Combined \(selected.count) memos")
            } catch {
                model.alertMessage = "Those memos couldn’t be combined: \(error.localizedDescription)"
            }
        }
    }

    private func announceCombine(_ confirmation: String) {
        copyFeedbackTrigger += 1
        UIAccessibility.post(notification: .announcement, argument: confirmation)
        showToast(confirmation)
    }

    // MARK: - Picking photos and files

    @MainActor
    private func loadPhotoItems(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        processingCount += 1
        Task { @MainActor in
            defer {
                processingCount = max(0, processingCount - 1)
                photoItems = []
            }
            var newOnes: [PendingAttachment] = []
            var failed = false
            for item in items {
                let isVideo = item.supportedContentTypes.contains { type in
                    type.conforms(to: .movie) || type.conforms(to: .video)
                }
                if isVideo {
                    guard let movie = try? await item.loadTransferable(type: PickedMovie.self) else {
                        failed = true
                        continue
                    }
                    defer { try? FileManager.default.removeItem(at: movie.url) }
                    var stagedFileName: String?
                    do {
                        let fileName = try VideoFiles.stagePending(from: movie.url)
                        stagedFileName = fileName
                        let processed = try await VideoFiles.inspectPending(fileName: fileName)
                        newOnes.append(PendingAttachment(video: processed))
                        stagedFileName = nil
                    } catch {
                        if let stagedFileName { VideoFiles.removePending(stagedFileName) }
                        failed = true
                    }
                } else {
                    guard let data = try? await item.loadTransferable(type: Data.self) else {
                        failed = true
                        continue
                    }
                    if let processed = await processImageData(data) {
                        newOnes.append(PendingAttachment(processed: processed))
                    } else {
                        failed = true
                    }
                }
            }
            appendPending(newOnes)
            if failed {
                model.alertMessage = "One of those items couldn’t be added. Try another one."
            }
        }
    }

    private func handleCameraCapture(_ capture: CameraCapture) {
        switch capture {
        case .photo(let data):
            addSingleImage(data)
        case .video(let url):
            addVideo(from: url)
        }
    }

    private func addSingleImage(_ data: Data) {
        processingCount += 1
        Task { @MainActor in
            defer { processingCount = max(0, processingCount - 1) }
            if let processed = await processImageData(data) {
                appendPending([PendingAttachment(processed: processed)])
            } else {
                model.alertMessage = "That photo couldn’t be added. Try again."
            }
        }
    }

    private func addVideo(from url: URL) {
        let fileName: String
        do {
            fileName = try VideoFiles.stagePending(from: url)
        } catch {
            model.alertMessage = "That video couldn’t be added. Try again."
            return
        }
        processingCount += 1
        Task { @MainActor in
            defer { processingCount = max(0, processingCount - 1) }
            do {
                let processed = try await VideoFiles.inspectPending(fileName: fileName)
                appendPending([PendingAttachment(video: processed)])
            } catch {
                VideoFiles.removePending(fileName)
                model.alertMessage = "That video couldn’t be added. Try again."
            }
        }
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            if (error as NSError).code != NSUserCancelledError {
                model.alertMessage = "That file couldn’t be opened."
            }
        case .success(let urls):
            guard !urls.isEmpty else { return }
            processingCount += 1
            Task { @MainActor in
                defer { processingCount = max(0, processingCount - 1) }
                var newOnes: [PendingAttachment] = []
                var failed = false
                for url in urls.prefix(5) {
                    let processed = await Task.detached(priority: .userInitiated) { () -> ImageFiles.Processed? in
                        let scoped = url.startAccessingSecurityScopedResource()
                        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                        guard let data = try? Data(contentsOf: url) else { return nil }
                        return ImageFiles.process(data: data)
                    }.value
                    if let processed {
                        newOnes.append(PendingAttachment(processed: processed))
                    } else {
                        failed = true
                    }
                }
                appendPending(newOnes)
                if failed {
                    model.alertMessage = "One of those files couldn’t be added. Try a photo."
                }
            }
        }
    }

    private func processImageData(_ data: Data) async -> ImageFiles.Processed? {
        await Task.detached(priority: .userInitiated) {
            ImageFiles.process(data: data)
        }.value
    }

    @MainActor
    private func appendPending(_ items: [PendingAttachment]) {
        guard !items.isEmpty else { return }
        let room = max(0, 5 - pendingAttachments.count)
        guard room > 0 else {
            model.alertMessage = "You can attach up to 5 items at a time."
            return
        }
        withAnimation(.snappy(duration: 0.28)) {
            pendingAttachments.append(contentsOf: items.prefix(room))
        }
        if items.count > room {
            model.alertMessage = "You can attach up to 5 items at a time."
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let attachments = pendingAttachments
        guard !text.isEmpty || !attachments.isEmpty else { return }

        let baseDate = Date()
        var created: [Message] = []
        var writtenImageFiles: [String] = []
        var committedVideoFiles: [String] = []
        var createdVideoMessages: [Message] = []
        var sentTextMessage: Message?

        do {
            if attachments.contains(where: \.isImage) {
                try ImageFiles.prepareDirectory()
            }
            if attachments.contains(where: \.isVideo) {
                try VideoFiles.prepareDirectory()
            }
            for (index, attachment) in attachments.enumerated() {
                let createdAt = baseDate.addingTimeInterval(Double(index) * 0.001)
                switch attachment.kind {
                case .image(let image):
                    let fileName = ImageFiles.newFileName(extension: image.fileExtension)
                    let url = ImageFiles.url(for: fileName)
                    try image.data.write(to: url, options: .atomic)
                    ImageFiles.protect(url)
                    writtenImageFiles.append(fileName)
                    let message = Message(
                        imageFileName: fileName,
                        imageWidth: image.width,
                        imageHeight: image.height,
                        createdAt: createdAt,
                        contact: contact
                    )
                    context.insert(message)
                    created.append(message)
                case .video(let video):
                    try VideoFiles.commitPending(video.fileName)
                    committedVideoFiles.append(video.fileName)
                    let message = Message(
                        duration: video.duration,
                        videoFileName: video.fileName,
                        videoWidth: video.width,
                        videoHeight: video.height,
                        createdAt: createdAt,
                        contact: contact
                    )
                    context.insert(message)
                    created.append(message)
                    createdVideoMessages.append(message)
                }
            }
            if !text.isEmpty {
                let message = Message(
                    text: text,
                    createdAt: baseDate.addingTimeInterval(Double(attachments.count) * 0.001),
                    contact: contact
                )
                context.insert(message)
                created.append(message)
                sentTextMessage = message
            }
            try context.save()
            for attachment in attachments {
                if case .video(let video) = attachment.kind {
                    VideoFiles.removePending(video.fileName)
                }
            }
            withAnimation(.snappy(duration: 0.28)) {
                pendingAttachments.removeAll()
                draft = ""
            }
            for message in createdVideoMessages {
                model.transcribeNewMessage(message, in: context)
            }
            if linkPreviewsEnabled,
               let sentTextMessage,
               let urlString = LinkPreviewExtractor.firstPreviewURLString(in: text) {
                let messageID = sentTextMessage.id
                Task { @MainActor in
                    await LinkPreviewLoader.load(for: messageID, urlString: urlString, in: context)
                }
            }
        } catch {
            for message in created {
                context.delete(message)
            }
            for fileName in writtenImageFiles {
                ImageFiles.remove(fileName)
            }
            for fileName in committedVideoFiles {
                VideoFiles.remove(fileName)
            }
            model.alertMessage = "That message could not be saved: \(error.localizedDescription)"
        }
    }
}

private struct PendingAttachment: Identifiable {
    let id = UUID()
    let kind: Kind

    enum Kind {
        case image(ImageFiles.Processed)
        case video(VideoFiles.Processed)
    }

    init(processed: ImageFiles.Processed) {
        kind = .image(processed)
    }

    init(video: VideoFiles.Processed) {
        kind = .video(video)
    }

    var isImage: Bool {
        if case .image = kind { return true }
        return false
    }

    var isVideo: Bool {
        if case .video = kind { return true }
        return false
    }

    var videoFileName: String? {
        if case .video(let video) = kind { return video.fileName }
        return nil
    }

    var thumbnail: Data? {
        switch kind {
        case .image(let processed):
            return processed.thumbnail
        case .video(let video):
            return video.thumbnail
        }
    }

    var isGIF: Bool {
        if case .image(let processed) = kind { return processed.isGIF }
        return false
    }

    var badgeText: String? {
        switch kind {
        case .image(let processed):
            return processed.isGIF ? "GIF" : nil
        case .video(let video):
            return durationText(video.duration)
        }
    }
}

// MARK: - Photo and GIF bubble

struct PhotoBubble: View {
    let message: Message
    let fileName: String
    let onTap: () -> Void
    let onCopy: () -> Void
    let onRemind: () -> Void
    let onSelect: () -> Void
    let onDelete: () -> Void

    private var size: CGSize {
        let maxWidth: CGFloat = 240
        let maxHeight: CGFloat = 300
        let aspect = max(message.imageAspectRatio, 0.05)
        var width = maxWidth
        var height = width / aspect
        if height > maxHeight {
            height = maxHeight
            width = height * aspect
        }
        return CGSize(width: max(72, width), height: max(72, height))
    }

    var body: some View {
        Button(action: onTap) {
            AttachmentImage(fileName: fileName)
                .frame(width: size.width, height: size.height)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.35), lineWidth: 0.8)
                }
                .shadow(color: .black.opacity(0.14), radius: 9, y: 3)
                .overlay(alignment: .topLeading) {
                    if message.isGIF {
                        badge("GIF")
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    Text(message.createdAt, style: .time)
                        .themeFont(.caption2, weight: .medium)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
                        .background(.black.opacity(0.45), in: Capsule())
                        .padding(8)
                }
                .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(action: onCopy) {
                Label(message.isGIF ? "Copy GIF" : "Copy Photo", systemImage: "doc.on.doc")
            }
            .tint(.primary)

            Button(action: onRemind) {
                Label(message.hasUpcomingReminder ? "Edit Reminder" : "Remind", systemImage: "bell")
            }
            .tint(.primary)

            Button(action: onSelect) {
                Label("Select", systemImage: "checkmark.circle")
            }
            .tint(.primary)

            Button(role: .destructive, action: onDelete) {
                Label(message.isGIF ? "Delete GIF" : "Delete Photo", systemImage: "trash")
            }
            .tint(.red)
        }
        .accessibilityLabel(message.isGIF ? "GIF" : "Photo")
        .accessibilityValue(message.createdAt.formatted(date: .omitted, time: .shortened))
        .accessibilityHint("Opens full screen")
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .themeFont(.caption2, weight: .bold)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3.5)
            .background(.black.opacity(0.45), in: Capsule())
            .padding(8)
    }
}

// MARK: - Voice bubble

struct VoiceBubble: View {
    let message: Message
    let isPlaying: Bool
    let isActive: Bool
    let progress: Double
    let isTranscribing: Bool
    let noAudioDetected: Bool
    let onPlay: () -> Void
    let onSeek: (Double) -> Void
    let onCopy: () -> Void
    let onRemind: () -> Void
    let onSelect: () -> Void
    let onDelete: () -> Void
    var floatsOverBackground: Bool = false

    @Environment(\.appTheme) private var theme
    @State private var isExpanded = true

    init(
        message: Message,
        isPlaying: Bool,
        isActive: Bool,
        progress: Double,
        isTranscribing: Bool,
        noAudioDetected: Bool,
        onPlay: @escaping () -> Void,
        onSeek: @escaping (Double) -> Void,
        onCopy: @escaping () -> Void,
        onRemind: @escaping () -> Void,
        onSelect: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        floatsOverBackground: Bool = false
    ) {
        self.message = message
        self.isPlaying = isPlaying
        self.isActive = isActive
        self.progress = progress
        self.isTranscribing = isTranscribing
        self.noAudioDetected = noAudioDetected
        self.onPlay = onPlay
        self.onSeek = onSeek
        self.onCopy = onCopy
        self.onRemind = onRemind
        self.onSelect = onSelect
        self.onDelete = onDelete
        self.floatsOverBackground = floatsOverBackground
    }

    private var transcript: String? {
        guard let text = message.transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else { return nil }
        return text
    }

    private var shownProgress: Double {
        isActive ? min(max(progress, 0), 1) : 0
    }

    private var shownTime: String {
        if isActive {
            return "\(durationText(shownProgress * message.duration)) / \(durationText(message.duration))"
        }
        return durationText(message.duration)
    }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            HStack(spacing: 8) {
                Button(action: onPlay) {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.body.weight(.semibold))
                        .frame(width: 32, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPlaying ? "Pause voice memo" : "Play voice memo")
                .accessibilityValue(durationText(message.duration))

                VStack(alignment: .leading, spacing: 3) {
                    PlaybackWaveform(
                        seed: message.id,
                        progress: shownProgress,
                        duration: message.duration,
                        onScrub: onSeek
                    )
                    .frame(width: 138)

                    HStack(spacing: 4) {
                        Text(shownTime)
                            .themeFont(.caption2).monospacedDigit()
                            .opacity(0.9)
                        Spacer(minLength: 0)
                        Text(message.createdAt, style: .time)
                            .themeFont(.caption2)
                            .opacity(0.78)
                    }
                    .frame(width: 138)
                }

                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        isExpanded.toggle()
                    }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.semibold))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .frame(width: 24, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Transcript")
                .accessibilityValue(isExpanded ? "Shown" : "Hidden")
                .accessibilityHint("Double tap to show or hide the transcript")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .foregroundStyle(theme.bubbleForegroundColor)
            .background(BubbleBackground())
            .contextMenu {
                Button(action: onCopy) {
                    Label(transcript == nil ? "Copy Memo" : "Copy Transcript", systemImage: "doc.on.doc")
                }
                .tint(.primary)

                Button(action: onRemind) {
                    Label(message.hasUpcomingReminder ? "Edit Reminder" : "Remind", systemImage: "bell")
                }
                .tint(.primary)

                Button(action: onSelect) {
                    Label("Select", systemImage: "checkmark.circle")
                }
                .tint(.primary)

                Button(role: .destructive, action: onDelete) {
                    Label("Delete Memo", systemImage: "trash")
                }
                .tint(.red)
            }

            if message.wasInterrupted {
                let interrupted = HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.circle.fill")
                    Text("Interrupted")
                }
                .themeFont(.caption2, weight: .medium)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Interrupted recording")

                if floatsOverBackground {
                    interrupted
                        .foregroundStyle(theme.textColor)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .glassEffect(.regular, in: .capsule)
                } else {
                    interrupted
                        .foregroundStyle(Palette.pin)
                        .padding(.trailing, 4)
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
                    .foregroundStyle(theme.textColor)
            } else if isTranscribing {
                TranscribingIndicator()
            } else if noAudioDetected {
                Text("No audio detected")
                    .foregroundStyle(theme.mutedTextColor)
            } else {
                Text("No transcript yet.")
                    .foregroundStyle(theme.mutedTextColor)
            }
        }
        .themeFont(.subheadline)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: 310, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contextMenu {
            if transcript != nil {
                Button(action: onCopy) {
                    Label("Copy Transcript", systemImage: "doc.on.doc")
                }
                .tint(.primary)
            }
            Button(action: onRemind) {
                Label(message.hasUpcomingReminder ? "Edit Reminder" : "Remind", systemImage: "bell")
            }
            .tint(.primary)
            Button(action: onSelect) {
                Label("Select", systemImage: "checkmark.circle")
            }
            .tint(.primary)
            Button(role: .destructive, action: onDelete) {
                Label("Delete Memo", systemImage: "trash")
            }
            .tint(.red)
        }
    }
}

// MARK: - Typed bubble

struct TextBubble: View {
    let message: Message
    let text: String
    var linkPreview: LinkPreview? = nil
    let onCopy: () -> Void
    let onRemind: () -> Void
    let onSelect: () -> Void
    let onDelete: () -> Void

    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(LinkText.attributed(text, linkColor: theme.bubbleForegroundColor))
                    .themeFont(.body)
                    .foregroundStyle(theme.bubbleForegroundColor)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(message.createdAt, style: .time)
                    .themeFont(.caption2)
                    .foregroundStyle(theme.bubbleForegroundColor.opacity(0.78))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(BubbleBackground())

            if let linkPreview {
                LinkPreviewCard(preview: linkPreview)
            }
        }
        .contextMenu {
            Button(action: onCopy) {
                Label("Copy Message", systemImage: "doc.on.doc")
            }
            .tint(.primary)
            Button(action: onRemind) {
                Label(message.hasUpcomingReminder ? "Edit Reminder" : "Remind", systemImage: "bell")
            }
            .tint(.primary)
            Button(action: onSelect) {
                Label("Select", systemImage: "checkmark.circle")
            }
            .tint(.primary)
            Button(role: .destructive, action: onDelete) {
                Label("Delete Message", systemImage: "trash")
            }
            .tint(.red)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Message")
        .accessibilityValue(accessibilityValue)
        .accessibilityAddTraits(.isStaticText)
    }

    private var accessibilityValue: String {
        var value = "\(text), \(message.createdAt.formatted(date: .omitted, time: .shortened))"
        if let linkPreview {
            value += ", link preview: \(linkPreview.title ?? linkPreview.domain)"
        }
        return value
    }
}
