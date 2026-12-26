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
    @Environment(\.colorScheme) private var environmentScheme
    @Environment(CustomThemeStore.self) private var customThemeStore

    let contact: Contact?
    var onCreated: ((Contact) -> Void)?
    private let systemColorScheme: ColorScheme?

    @State private var name: String
    @State private var photoData: Data?
    @State private var mode: AvatarMode
    @State private var draftEmoji: String
    @State private var draftColorID: String
    @State private var photoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var photoError: String?
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?
    @State private var draftThemeID: String
    @State private var showingThemePicker = false

    init(contact: Contact?, systemColorScheme: ColorScheme? = nil, onCreated: ((Contact) -> Void)? = nil) {
        self.contact = contact
        self.onCreated = onCreated
        self.systemColorScheme = systemColorScheme
        let existingEmoji = AvatarPalette.sanitizedEmoji(contact?.avatarEmoji ?? "")
        _name = State(initialValue: contact?.name ?? "")
        _photoData = State(initialValue: contact?.photoData)
        _mode = State(initialValue: existingEmoji.isEmpty ? .photo : .emoji)
        _draftEmoji = State(initialValue: existingEmoji.isEmpty ? "🙂" : existingEmoji)
        _draftColorID = State(initialValue: AvatarPalette.option(for: contact?.avatarColorID).id)
        _draftThemeID = State(initialValue: AppTheme.storedID(for: contact?.themeID) ?? AppTheme.glassID)
    }

    private var draftTheme: AppTheme {
        if let custom = customThemeStore.theme(id: draftThemeID) {
            return custom
        }
        return AppTheme.theme(id: draftThemeID)
    }

    private var baseScheme: ColorScheme {
        systemColorScheme ?? environmentScheme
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
                            .foregroundStyle(draftTheme.textColor)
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

                    themeSection

                    if let photoError {
                        Text(photoError)
                            .themeFont(.footnote)
                            .foregroundStyle(.red)
                            .padding(.horizontal, 20)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .themeFont(.footnote)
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
                                .themeFont(.body)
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
                ConversationBackdropView(theme: draftTheme, scrimBoost: 0.22)
                    .ignoresSafeArea()
            }
            .toolbarBackground(
                draftTheme.isGlass ? .automatic : .hidden,
                for: .navigationBar
            )
            .toolbarColorScheme(draftTheme.preferredColorScheme, for: .navigationBar)
            .navigationTitle(contact == nil ? "New Person" : "Edit Person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(draftTheme.textColor)
                        .tint(draftTheme.textColor)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(contact == nil ? "Create" : "Save") { save() }
                        .foregroundStyle(draftTheme.textColor)
                        .tint(draftTheme.textColor)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .sheet(isPresented: $showingThemePicker) {
                ThemePickerView(
                    selection: $draftThemeID,
                    personName: trimmedName.isEmpty ? (contact?.name ?? "Someone") : trimmedName,
                    photoData: mode == .photo ? photoData : nil,
                    emoji: mode == .emoji ? (draftEmoji.isEmpty ? "🙂" : draftEmoji) : nil,
                    colorID: draftColorID,
                    baseScheme: baseScheme
                )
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
        .environment(\.appTheme, draftTheme)
        .environment(\.font, draftTheme.fontChoice.font(.body))
        .environment(\.colorScheme, draftTheme.preferredColorScheme ?? baseScheme)
        .tint(draftTheme.textColor)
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

    @ViewBuilder
    private func sectionHeader(_ title: String) -> some View {
        if draftTheme.isGlass {
            Text(title)
                .themeFont(.footnote, weight: .semibold)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
        } else {
            Text(title)
                .themeFont(.footnote, weight: .semibold)
                .foregroundStyle(draftTheme.textColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .glassEffect(.regular, in: .capsule)
                .padding(.horizontal, 14)
        }
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Theme")

            Button {
                showingThemePicker = true
            } label: {
                HStack(spacing: 12) {
                    ThemeSwatch(theme: draftTheme, cornerRadius: 12)
                        .frame(width: 42, height: 42)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(draftTheme.name)
                            .themeFont(.body, weight: .medium)
                        Text(draftTheme.isGlass
                             ? "Default iOS glass"
                             : "\(draftTheme.fontChoice.title) · \(draftTheme.isDark ? "Dark" : "Light")")
                            .themeFont(.footnote)
                            .foregroundStyle(draftTheme.mutedTextColor)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(draftTheme.mutedTextColor)
                }
                .foregroundStyle(draftTheme.textColor)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Conversation theme")
            .accessibilityValue(draftTheme.name)
            .accessibilityHint("Opens theme picker")
        }
    }

    @ViewBuilder
    private var photoSection: some View {
        photoSectionContent(textColor: draftTheme.textColor)
    }

    private func photoSectionContent(textColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Photo")

            VStack(alignment: .leading, spacing: 12) {
                if photoData != nil {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Change Photo", systemImage: "photo")
                            .foregroundStyle(textColor)
                    }
                    .buttonStyle(.glass)
                    .tint(textColor)

                    Button("Remove Photo", role: .destructive) {
                        photoData = nil
                    }
                    .themeFont(.subheadline)
                } else {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Choose Photo", systemImage: "photo")
                            .foregroundStyle(textColor)
                    }
                    .buttonStyle(.glass)
                    .tint(textColor)
                }

                if isLoadingPhoto {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading photo…")
                            .themeFont(.subheadline)
                            .foregroundStyle(draftTheme.mutedTextColor)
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
                        .foregroundStyle(draftEmoji.isEmpty ? draftTheme.mutedTextColor : draftTheme.textColor)
                        .frame(minWidth: 36)

                    Text(draftEmoji.isEmpty ? "Choose an emoji" : "Change emoji")
                        .themeFont(.body, weight: .medium)
                        .foregroundStyle(draftTheme.textColor)

                    Spacer(minLength: 0)

                    Image(systemName: "face.smiling")
                        .font(.title3)
                        .foregroundStyle(draftTheme.mutedTextColor)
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

        if let contact {
            contact.name = trimmedName
            contact.photoData = finalPhoto
            contact.avatarEmoji = finalEmoji
            contact.avatarColorID = finalColorID
            contact.themeID = AppTheme.storedID(for: draftThemeID)
            do {
                try context.save()
            } catch {
                errorMessage = "Couldn’t save: \(error.localizedDescription)"
                return
            }
            dismiss()
        } else {
            let created = Contact(
                name: trimmedName,
                photoData: finalPhoto,
                avatarEmoji: finalEmoji,
                avatarColorID: finalColorID,
                themeID: AppTheme.storedID(for: draftThemeID)
            )
            context.insert(created)
            do {
                try context.save()
            } catch {
                context.delete(created)
                errorMessage = "Couldn’t save: \(error.localizedDescription)"
                return
            }
            dismiss()
            onCreated?(created)
        }
    }

    private func deleteContact() {
        guard let contact else { return }
        Library.delete(contact: contact, in: context)
        dismiss()
    }
}
