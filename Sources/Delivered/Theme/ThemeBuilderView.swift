import SwiftUI

/// Build a theme in one sheet: a live sample over the chosen background,
/// then Name, Font, Bubble Color and Background. Saving stores it in My
/// Themes and wears it straight away; editing an existing custom theme can
/// also delete it. The background fills the whole sheet like the look itself.
struct ThemeBuilderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var store

    private let original: AppTheme?
    private let draftID: String

    @State private var name: String
    @State private var fontID: String
    @State private var bubbleID: String
    @State private var backgroundDraft: BackgroundDraft
    @State private var showingBackgroundPicker = false
    @State private var isConfirmingDelete = false

    init(route: ThemeBuilderRoute) {
        let base = route.theme
        self.original = route.isNew ? nil : base
        self.draftID = route.isNew ? UUID().uuidString : base.id
        _name = State(initialValue: route.isNew ? "" : base.name)
        _fontID = State(initialValue: base.fontChoice.rawValue)
        _bubbleID = State(initialValue: base.bubbleChoice.id)
        var background = BackgroundDraft.loaded(from: base.background)
        // A new theme that starts from a photo background gets its own copy
        // of the image file, so deleting the original never breaks it.
        if route.isNew, base.background?.kind == .photo {
            background.photoChanged = true
        }
        _backgroundDraft = State(initialValue: background)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var draftTheme: AppTheme {
        AppTheme(
            id: draftID,
            name: trimmedName.isEmpty ? "My Theme" : trimmedName,
            fontID: fontID,
            bubbleID: bubbleID,
            background: backgroundDraft.background
        )
    }

    private var previewPerson: BackgroundPreviewPerson {
        BackgroundPreviewPerson(name: "Someone", mode: .photo, photoData: nil, emoji: "", colorID: "")
    }

    private var backgroundRowTitle: String {
        guard let background = backgroundDraft.background else { return "Default" }
        switch background.kind {
        case .color: return "Custom Color"
        case .motion: return background.effect?.title ?? "Live"
        case .photo: return "Photo"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    samplePreview
                    nameSection
                    fontSection
                    bubbleSection
                    backgroundSection
                    if original != nil {
                        deleteSection
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
            .background {
                ThreadBackgroundView(
                    background: backgroundDraft.background,
                    stagedPhotoData: backgroundDraft.photoData,
                    stagedPhotoID: backgroundDraft.photoID
                )
                .environment(\.appTheme, draftTheme)
                .ignoresSafeArea()
            }
            .navigationTitle(original == nil ? "New Theme" : "Edit Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(original == nil ? "Create" : "Save") { save() }
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                        .tint(.primary)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .sheet(isPresented: $showingBackgroundPicker) {
                BackgroundPickerView(
                    draft: $backgroundDraft,
                    person: previewPerson,
                    previewTheme: draftTheme
                )
            }
            .alert(
                "Delete “\(original?.name ?? "")”?",
                isPresented: $isConfirmingDelete
            ) {
                Button("Delete", role: .destructive) { deleteTheme() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the theme from this iPhone. Your conversations are not affected. This can’t be undone.")
            }
        }
    }

    // MARK: - Sample

    private var samplePreview: some View {
        ThreadBackgroundPreview(
            background: backgroundDraft.background,
            stagedPhotoData: backgroundDraft.photoData,
            stagedPhotoID: backgroundDraft.photoID,
            person: previewPerson,
            showsChangePill: false,
            showsBackdrop: false,
            previewTheme: draftTheme
        )
        .frame(height: 186)
        .padding(.horizontal, 6)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Name

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader("Name")
            TextField("My Theme", text: $name)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .themeFont(.body)
                .padding(.horizontal, 16)
                .frame(minHeight: 48)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 16)
                .accessibilityLabel("Theme name")
        }
    }

    // MARK: - Font

    private var fontSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader("Font")
                Spacer()
                Text(ThemeFontChoice(rawValue: fontID)?.title ?? "System")
                    .themeFont(.footnote, weight: .medium)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 16)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ThemeFontChoice.allCases) { choice in
                        fontChip(choice)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 4)
            }
        }
    }

    private func fontChip(_ choice: ThemeFontChoice) -> some View {
        let selected = fontID == choice.rawValue
        return Button {
            fontID = choice.rawValue
        } label: {
            VStack(spacing: 3) {
                Text("Aa")
                    .font(choice.font(.title3, weight: .medium))
                Text(choice.title)
                    .font(choice.font(.caption2, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.primary)
            .frame(width: 76, height: 64)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        selected ? draftTheme.bubbleChoice.base : Color.primary.opacity(0.10),
                        lineWidth: selected ? 2.5 : 1
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(choice.title) font")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Bubble color

    private var bubbleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionHeader("Bubble Color")
                Spacer()
                Text(BubbleColorChoice.option(for: bubbleID).name)
                    .themeFont(.footnote, weight: .medium)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 16)
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6),
                spacing: 12
            ) {
                ForEach(BubbleColorChoice.all) { option in
                    let selected = bubbleID == option.id
                    Button {
                        bubbleID = option.id
                    } label: {
                        ZStack {
                            Circle()
                                .fill(option.gradient)
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                                    .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
                            }
                        }
                        .frame(width: 42, height: 42)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    .white.opacity(selected ? 0.95 : 0.30),
                                    lineWidth: selected ? 2 : 0.7
                                )
                        }
                        .shadow(color: option.deep.opacity(0.28), radius: 3, y: 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(option.name) bubbles")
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

    // MARK: - Background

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
                    Text(backgroundRowTitle)
                        .themeFont(.body, weight: .medium)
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
            .accessibilityLabel("Background")
            .accessibilityValue(backgroundRowTitle)
            .accessibilityHint("Opens the background picker")
        }
    }

    private var deleteSection: some View {
        Button(role: .destructive) {
            isConfirmingDelete = true
        } label: {
            Text("Delete Theme")
                .themeFont(.body)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.red)
        .padding(.top, 6)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .themeFont(.footnote, weight: .semibold)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 14)
    }

    // MARK: - Actions

    private func save() {
        guard !trimmedName.isEmpty else { return }
        let resolved = backgroundDraft.resolved(existingFileName: original?.background?.photoFileName)
        var theme = draftTheme
        theme.name = trimmedName
        theme.background = resolved.background
        store.saveCustomTheme(theme, replacing: original)
        dismiss()
    }

    private func deleteTheme() {
        guard let original else { return }
        store.deleteCustomTheme(original)
        dismiss()
    }
}
