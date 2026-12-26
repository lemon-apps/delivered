import PhotosUI
import SwiftData
import SwiftUI
import UIKit

enum AvatarMode: String, CaseIterable, Identifiable {
    case photo
    case emoji

    var id: String { rawValue }

    var title: String {
        switch self {
        case .photo: return "Photo"
        case .emoji: return "Emoji"
        }
    }
}

/// Create a person or edit one: name, avatar photo or emoji on a colour, and
/// delete for an existing person. Avatar changes are drafted here and saved with
/// Create / Save.
struct ContactEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let contact: Contact?
    var onCreated: ((Contact) -> Void)?

    @State private var name: String
    @State private var photoData: Data?
    @State private var mode: AvatarMode
    @State private var draftEmoji: String
    @State private var draftColorID: String
    @State private var photoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var photoError: String?
    @State private var backgroundDraft: BackgroundDraft
    @State private var showingBackgroundPicker = false
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    init(contact: Contact?, onCreated: ((Contact) -> Void)? = nil) {
        self.contact = contact
        self.onCreated = onCreated
        let existingEmoji = AvatarPalette.sanitizedEmoji(contact?.avatarEmoji ?? "")
        _name = State(initialValue: contact?.name ?? "")
        _photoData = State(initialValue: contact?.photoData)
        _mode = State(initialValue: existingEmoji.isEmpty ? .photo : .emoji)
        _draftEmoji = State(initialValue: existingEmoji.isEmpty ? "🙂" : existingEmoji)
        _draftColorID = State(initialValue: AvatarPalette.option(for: contact?.avatarColorID).id)
        _backgroundDraft = State(initialValue: BackgroundDraft.loaded(from: contact?.background))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    AvatarCircle(
                        name: trimmedName.isEmpty ? "Someone" : trimmedName,
                        photoData: mode == .photo ? photoData : nil,
                        emoji: mode == .emoji ? draftEmoji : nil,
                        colorID: draftColorID,
                        size: 104,
                        showsBorder: false
                    )
                    .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(avatarAccessibilityLabel)

                    VStack(alignment: .leading, spacing: 10) {
                        sectionHeader("Name")

                        TextField("Name", text: $name)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 48)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .padding(.horizontal, 16)
                    }

                    Picker("Avatar style", selection: $mode) {
                        ForEach(AvatarMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 16)
                    .accessibilityLabel("Avatar style")

                    switch mode {
                    case .photo:
                        photoSection
                    case .emoji:
                        emojiSection
                        colorSection
                    }

                    backgroundSection

                    if let photoError {
                        Text(photoError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(.horizontal, 20)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 20)
                    }

                    if let contact {
                        Button(role: .destructive) {
                            isConfirmingDelete = true
                        } label: {
                            Text("Delete \(contact.name)")
                                .font(.body)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.red)
                        .padding(.top, 6)
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background {
                // The whole sheet is the live preview of this thread's
                // background; the row below just opens the picker.
                ThreadBackgroundView(
                    background: backgroundDraft.background,
                    stagedPhotoData: backgroundDraft.photoData,
                    stagedPhotoID: backgroundDraft.photoID
                )
                .ignoresSafeArea()
            }
            .toolbarBackground(
                backgroundDraft.background == nil ? .automatic : .visible,
                for: .navigationBar
            )
            .navigationTitle(contact == nil ? "New Person" : "Edit Person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(contact == nil ? "Create" : "Save") { save() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onChange(of: photoItem) { _, item in
                loadPhoto(item)
            }
            .onChange(of: mode) { _, newMode in
                UIApplication.shared.sendAction(
                    #selector(UIResponder.resignFirstResponder),
                    to: nil,
                    from: nil,
                    for: nil
                )
                if newMode == .emoji, draftEmoji.isEmpty {
                    draftEmoji = "🙂"
                }
            }
            .sheet(isPresented: $showingBackgroundPicker) {
                BackgroundPickerView(
                    draft: $backgroundDraft,
                    person: previewPerson
                )
            }
            .alert(
                "Delete “\(contact?.name ?? "")”?",
                isPresented: $isConfirmingDelete
            ) {
                Button("Delete", role: .destructive) { deleteContact() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes your whole conversation with \(contact?.name ?? "this person"), including every voice memo and message in it. This can’t be undone.")
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var avatarAccessibilityLabel: String {
        if mode == .emoji, !draftEmoji.isEmpty {
            let colorName = AvatarPalette.option(for: draftColorID).name.lowercased()
            return "Emoji avatar \(draftEmoji) on \(colorName) background"
        }
        if mode == .photo, photoData != nil {
            return "Photo avatar"
        }
        return "Initials avatar"
    }

    private var previewPerson: BackgroundPreviewPerson {
        BackgroundPreviewPerson(
            name: trimmedName,
            mode: mode,
            photoData: photoData,
            emoji: draftEmoji,
            colorID: draftColorID
        )
    }

    private var backgroundSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Background")

            Button {
                showingBackgroundPicker = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "paintbrush.pointed")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .frame(width: 28, height: 28)

                    Text(backgroundRowValue)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(16)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 16)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Change Background")
            .accessibilityValue(backgroundAccessibilityValue)
            .accessibilityHint("Opens the background picker")
        }
    }

    private var backgroundRowValue: String {
        guard let background = backgroundDraft.background else { return "Default" }
        switch background.kind {
        case .color:
            return "Custom Color"
        case .motion:
            return background.effect?.title ?? "Live"
        case .photo:
            return "Photo"
        }
    }

    private var backgroundAccessibilityValue: String {
        guard let background = backgroundDraft.background else { return "Default" }
        switch background.kind {
        case .color:
            return "Custom color"
        case .motion:
            return "\(background.effect?.title ?? "Animated"), animated"
        case .photo:
            return "Photo"
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
    }

    @ViewBuilder
    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Photo")

            VStack(alignment: .leading, spacing: 12) {
                if photoData != nil {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Change Photo", systemImage: "photo")
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)

                    Button("Remove Photo", role: .destructive) {
                        photoData = nil
                    }
                    .font(.subheadline)
                } else {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Choose Photo", systemImage: "photo")
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)
                }

                if isLoadingPhoto {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading photo…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 16)
        }
    }

    private var emojiSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Emoji")

            ZStack {
                HStack(spacing: 12) {
                    Text(draftEmoji.isEmpty ? "Pick an emoji" : draftEmoji)
                        .font(draftEmoji.isEmpty ? .body : .system(size: 30))
                        .foregroundStyle(draftEmoji.isEmpty ? .secondary : .primary)
                        .frame(minWidth: 36)

                    Text(draftEmoji.isEmpty ? "Choose an emoji" : "Change emoji")
                        .font(.body.weight(.medium))

                    Spacer(minLength: 0)

                    Image(systemName: "face.smiling")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(
                    Color.primary.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .accessibilityHidden(true)

                EmojiKeyboardField(emoji: $draftEmoji)
                    .frame(height: 56)
            }
            .padding(.horizontal, 16)
        }
    }

    private var colorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Background Color")

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6),
                spacing: 12
            ) {
                ForEach(AvatarPalette.options) { option in
                    let selected = draftColorID == option.id
                    Button {
                        draftColorID = option.id
                    } label: {
                        ZStack {
                            Circle()
                                .fill(option.color.gradient)
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(
                                        option.id == "yellow"
                                            ? Color.black.opacity(0.72)
                                            : Color.white
                                    )
                                    .shadow(color: .black.opacity(0.16), radius: 1, y: 1)
                            }
                        }
                        .frame(width: 42, height: 42)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    .white.opacity(selected ? 0.9 : 0.3),
                                    lineWidth: selected ? 2 : 0.7
                                )
                        }
                        .shadow(color: option.color.opacity(0.28), radius: 3, y: 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(option.name) background")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 16)
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        isLoadingPhoto = true
        Task { @MainActor in
            defer { isLoadingPhoto = false }
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let processed = ContactPhoto.process(data) {
                    photoData = processed
                    photoError = nil
                } else {
                    photoError = "That photo couldn’t be loaded. Try another one."
                }
            } catch {
                photoError = "That photo couldn’t be loaded. Try another one."
            }
        }
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }

        let finalEmoji: String?
        let finalColorID: String?
        let finalPhoto: Data?

        switch mode {
        case .photo:
            finalEmoji = nil
            finalColorID = nil
            finalPhoto = photoData
        case .emoji:
            let cleaned = AvatarPalette.sanitizedEmoji(draftEmoji)
            guard !cleaned.isEmpty else { return }
            finalEmoji = cleaned
            finalColorID = AvatarPalette.option(for: draftColorID).id
            finalPhoto = nil
        }

        let oldBackgroundFileName = contact?.background?.photoFileName
        let resolved = resolveBackgroundForSaving()
        let finalBackground = resolved.background

        if let contact {
            contact.name = trimmedName
            contact.photoData = finalPhoto
            contact.avatarEmoji = finalEmoji
            contact.avatarColorID = finalColorID
            contact.background = finalBackground
            do {
                try context.save()
            } catch {
                if let written = resolved.writtenFileName {
                    BackgroundFiles.remove(written)
                }
                errorMessage = "Couldn’t save: \(error.localizedDescription)"
                return
            }
            if let oldBackgroundFileName, oldBackgroundFileName != finalBackground?.photoFileName {
                BackgroundFiles.remove(oldBackgroundFileName)
            }
            dismiss()
        } else {
            let created = Contact(
                name: trimmedName,
                photoData: finalPhoto,
                avatarEmoji: finalEmoji,
                avatarColorID: finalColorID
            )
            created.background = finalBackground
            context.insert(created)
            do {
                try context.save()
            } catch {
                context.delete(created)
                if let written = resolved.writtenFileName {
                    BackgroundFiles.remove(written)
                }
                errorMessage = "Couldn’t save: \(error.localizedDescription)"
                return
            }
            dismiss()
            onCreated?(created)
        }
    }

    /// Works out the background to store, writing a freshly picked photo into
    /// the Backgrounds folder only now (so cancelling never leaves files behind).
    private func resolveBackgroundForSaving() -> (background: ThreadBackground?, writtenFileName: String?) {
        guard var background = backgroundDraft.background else { return (nil, nil) }
        background.hue = ThreadBackground.wrapHue(background.hue)

        guard background.kind == .photo else {
            background.photoFileName = nil
            return (background, nil)
        }

        let existingName = background.photoFileName
        if !backgroundDraft.photoChanged, let existingName, BackgroundFiles.exists(existingName) {
            background.photoFileName = existingName
            return (background, nil)
        }

        if let data = backgroundDraft.photoData {
            do {
                try BackgroundFiles.prepareDirectory()
                let fileName = BackgroundFiles.newFileName()
                let url = BackgroundFiles.url(for: fileName)
                try data.write(to: url, options: .atomic)
                BackgroundFiles.protect(url)
                background.photoFileName = fileName
                return (background, fileName)
            } catch {
                // Fall through to the existing photo if there is one.
            }
        }

        if let existingName, BackgroundFiles.exists(existingName) {
            background.photoFileName = existingName
            return (background, nil)
        }

        // A photo background with no readable image is simply the default.
        return (nil, nil)
    }

    private func deleteContact() {
        guard let contact else { return }
        Library.delete(contact: contact, in: context)
        dismiss()
    }
}
