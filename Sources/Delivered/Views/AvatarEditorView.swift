import PhotosUI
import SwiftUI
import UIKit

enum AvatarMode: String, CaseIterable, Identifiable {
    case photo
    case emoji
    case initials

    var id: String { rawValue }

    var title: String {
        switch self {
        case .photo: return "Photo"
        case .emoji: return "Emoji"
        case .initials: return "Initials"
        }
    }
}

/// Contacts-style avatar editor: a photo, an emoji on a coloured background,
/// or plain initials. Changes are drafted here and applied with Done.
struct AvatarEditorView: View {
    let name: String
    @Binding var photoData: Data?
    @Binding var emoji: String?
    @Binding var colorID: String?

    @Environment(\.dismiss) private var dismiss

    @State private var mode: AvatarMode
    @State private var draftPhoto: Data?
    @State private var draftEmoji: String
    @State private var draftColorID: String
    @State private var photoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var errorMessage: String?

    init(
        name: String,
        photoData: Binding<Data?>,
        emoji: Binding<String?>,
        colorID: Binding<String?>
    ) {
        self.name = name
        _photoData = photoData
        _emoji = emoji
        _colorID = colorID

        let existingEmoji = AvatarPalette.sanitizedEmoji(emoji.wrappedValue ?? "")
        let existingPhoto = photoData.wrappedValue
        _mode = State(initialValue: existingEmoji.isEmpty
            ? (existingPhoto != nil ? .photo : .initials)
            : .emoji)
        _draftPhoto = State(initialValue: existingPhoto)
        _draftEmoji = State(initialValue: existingEmoji.isEmpty ? "🙂" : existingEmoji)
        _draftColorID = State(initialValue: AvatarPalette.option(for: colorID.wrappedValue).id)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    AvatarCircle(
                        name: name,
                        photoData: mode == .photo ? draftPhoto : nil,
                        emoji: mode == .emoji ? draftEmoji : nil,
                        colorID: draftColorID,
                        size: 112
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .accessibilityLabel("Avatar preview")
                } footer: {
                    Text("Choose a photo, or pick an emoji and a background color. Without either, initials are shown.")
                }

                Section {
                    Picker("Avatar style", selection: $mode) {
                        ForEach(AvatarMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Avatar style")
                }

                switch mode {
                case .photo:
                    photoSection
                case .emoji:
                    emojiSection
                    colorSection
                case .initials:
                    initialsSection
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(DeliveredBackground())
            .navigationTitle("Edit Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { apply() }
                        .disabled(!canApply)
                }
            }
            .onChange(of: photoItem) { _, item in
                loadPhoto(item)
            }
            .onChange(of: mode) { _, newMode in
                if newMode == .emoji, draftEmoji.isEmpty {
                    draftEmoji = "🙂"
                }
            }
        }
    }

    private var canApply: Bool {
        mode != .emoji || !draftEmoji.isEmpty
    }

    @ViewBuilder
    private var photoSection: some View {
        Section("Photo") {
            if draftPhoto != nil {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label("Change Photo", systemImage: "photo")
                }
                .buttonStyle(.glass)

                Button("Remove Photo", role: .destructive) {
                    draftPhoto = nil
                }
                .font(.subheadline)
            } else {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label("Choose Photo", systemImage: "photo")
                }
                .buttonStyle(.glass)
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
    }

    private var emojiSection: some View {
        Section("Emoji") {
            HStack(spacing: 12) {
                TextField("Emoji", text: $draftEmoji)
                    .font(.system(size: 28))
                    .multilineTextAlignment(.center)
                    .frame(width: 58, height: 46)
                    .background(
                        Color.primary.opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                    )
                    .onChange(of: draftEmoji) { _, newValue in
                        let clean = AvatarPalette.sanitizedEmoji(newValue)
                        if clean != newValue {
                            draftEmoji = clean
                        }
                    }
                    .accessibilityLabel("Emoji")

                VStack(alignment: .leading, spacing: 2) {
                    Text("Pick or type an emoji")
                        .font(.subheadline.weight(.medium))
                    Text("Use the emoji keyboard to choose any emoji.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 2)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 8),
                spacing: 6
            ) {
                ForEach(AvatarPalette.suggestedEmojis, id: \.self) { item in
                    Button {
                        draftEmoji = item
                    } label: {
                        Text(item)
                            .font(.system(size: 25))
                            .frame(width: 36, height: 36)
                            .background(
                                draftEmoji == item ? Color.primary.opacity(0.12) : Color.clear,
                                in: Circle()
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Emoji \(item)")
                    .accessibilityAddTraits(draftEmoji == item ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var colorSection: some View {
        Section("Background Color") {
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
            .padding(.vertical, 6)
        }
    }

    private var initialsSection: some View {
        Section {
            Text("Initials are taken from the name: \(Contact.initials(for: name)).")
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
                    draftPhoto = processed
                    errorMessage = nil
                } else {
                    errorMessage = "That photo couldn’t be loaded. Try another one."
                }
            } catch {
                errorMessage = "That photo couldn’t be loaded. Try another one."
            }
        }
    }

    private func apply() {
        switch mode {
        case .photo:
            photoData = draftPhoto
            emoji = nil
            colorID = nil
        case .emoji:
            guard !draftEmoji.isEmpty else { return }
            photoData = nil
            emoji = draftEmoji
            colorID = draftColorID
        case .initials:
            photoData = nil
            emoji = nil
            colorID = nil
        }
        dismiss()
    }
}
