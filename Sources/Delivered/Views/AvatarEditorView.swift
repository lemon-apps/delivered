import PhotosUI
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

/// Contacts-style avatar editor: a photo, or an emoji on a coloured
/// background. Changes are drafted here and applied with Done.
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
        _mode = State(initialValue: existingEmoji.isEmpty ? .photo : .emoji)
        _draftPhoto = State(initialValue: existingPhoto)
        _draftEmoji = State(initialValue: existingEmoji.isEmpty ? "🙂" : existingEmoji)
        _draftColorID = State(initialValue: AvatarPalette.option(for: colorID.wrappedValue).id)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(spacing: 16) {
                        AvatarCircle(
                            name: name,
                            photoData: mode == .photo ? draftPhoto : nil,
                            emoji: mode == .emoji ? draftEmoji : nil,
                            colorID: draftColorID,
                            size: 112,
                            showsBorder: false
                        )
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Avatar preview")

                        Picker("Avatar style", selection: $mode) {
                            ForEach(AvatarMode.allCases) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Avatar style")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    switch mode {
                    case .photo:
                        photoSection
                    case .emoji:
                        emojiSection
                        colorSection
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(.horizontal, 20)
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(DeliveredBackground())
            .navigationTitle("Edit Photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { apply() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                        .disabled(!canApply)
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
        }
    }

    private var canApply: Bool {
        mode != .emoji || !draftEmoji.isEmpty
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
                if draftPhoto != nil {
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("Change Photo", systemImage: "photo")
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)

                    Button("Remove Photo", role: .destructive) {
                        draftPhoto = nil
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
        }
        dismiss()
    }
}
