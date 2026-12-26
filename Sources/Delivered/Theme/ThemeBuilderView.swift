import PhotosUI
import SwiftUI
import UIKit

/// Creates or edits a custom Ditto-style conversation theme: name, font,
/// background/text/bubble colours, and a wallpaper (none, a bundled scene, or
/// a photo). The whole editor is a live preview.
struct ThemeBuilderView: View {
    let editing: AppTheme?
    let seed: AppTheme?
    let personName: String
    let photoData: Data?
    let emoji: String?
    let colorID: String?
    let baseScheme: ColorScheme
    let onSaved: (AppTheme) -> Void
    let onDeleted: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(CustomThemeStore.self) private var store

    @State private var name: String
    @State private var fontChoice: ThemeFontChoice
    @State private var backgroundColor: Color
    @State private var textColor: Color
    @State private var bubbleColor: Color
    @State private var wallpaperChoice: WallpaperChoice
    @State private var scrimOpacity: Double
    @State private var currentPhotoFileName: String?
    @State private var stagedFileNames: Set<String> = []
    @State private var photoItem: PhotosPickerItem?
    @State private var photoLoadTask: Task<Void, Never>?
    @State private var isLoadingPhoto = false
    @State private var photoError: String?
    @State private var isConfirmingDelete = false
    @State private var didFinish = false

    private enum WallpaperChoice: Equatable {
        case none
        case bundled(String)
        case photo
    }

    init(
        editing: AppTheme?,
        seed: AppTheme?,
        personName: String,
        photoData: Data?,
        emoji: String?,
        colorID: String?,
        baseScheme: ColorScheme,
        onSaved: @escaping (AppTheme) -> Void,
        onDeleted: @escaping (String) -> Void
    ) {
        self.editing = editing
        self.seed = seed
        self.personName = personName
        self.photoData = photoData
        self.emoji = emoji
        self.colorID = colorID
        self.baseScheme = baseScheme
        self.onSaved = onSaved
        self.onDeleted = onDeleted

        let source = editing ?? seed
        if let source, let core = source.core {
            _name = State(initialValue: editing == nil ? "My Theme" : source.name)
            _fontChoice = State(initialValue: source.fontChoice)
            _backgroundColor = State(initialValue: core.background.color)
            _textColor = State(initialValue: core.text.color)
            _bubbleColor = State(initialValue: core.primary.color)
            if let photo = source.backgroundPhotoFileName {
                _wallpaperChoice = State(initialValue: .photo)
                _currentPhotoFileName = State(initialValue: photo)
            } else if let imageName = source.backgroundImageName {
                _wallpaperChoice = State(initialValue: .bundled(imageName))
                _currentPhotoFileName = State(initialValue: nil)
            } else {
                _wallpaperChoice = State(initialValue: .none)
                _currentPhotoFileName = State(initialValue: nil)
            }
            _scrimOpacity = State(initialValue: source.scrimOpacity > 0 ? source.scrimOpacity : 0.22)
        } else {
            _name = State(initialValue: "My Theme")
            _fontChoice = State(initialValue: .system)
            _backgroundColor = State(initialValue: Color(red: 0.95, green: 0.96, blue: 0.98))
            _textColor = State(initialValue: Color(red: 0.08, green: 0.09, blue: 0.12))
            _bubbleColor = State(initialValue: Palette.bubble)
            _wallpaperChoice = State(initialValue: .none)
            _currentPhotoFileName = State(initialValue: nil)
            _scrimOpacity = State(initialValue: 0.22)
        }
    }

    private var draftTheme: AppTheme {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = trimmed.isEmpty ? (editing?.name ?? "My Theme") : String(trimmed.prefix(28))
        let bundled: String? = {
            if case .bundled(let wallpaper) = wallpaperChoice { return wallpaper }
            return nil
        }()
        let photo: String? = wallpaperChoice == .photo ? currentPhotoFileName : nil
        return AppTheme(
            id: editing?.id ?? (AppTheme.customPrefix + "draft"),
            name: displayName,
            emoji: editing?.emoji ?? "🎨",
            fontChoice: fontChoice,
            core: ThemeCore(
                background: backgroundColor.themeHSL,
                text: textColor.themeHSL,
                primary: bubbleColor.themeHSL
            ),
            backgroundImageName: bundled,
            scrimOpacity: (bundled != nil || photo != nil) ? scrimOpacity : 0,
            backgroundPhotoFileName: photo
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ConversationBackdropView(theme: draftTheme, scrimBoost: 0.10)

                ScrollView {
                    VStack(spacing: 14) {
                        ThemeThreadPreview(
                            name: personName,
                            photoData: photoData,
                            emoji: emoji,
                            colorID: colorID
                        )
                        .padding(.horizontal, 16)
                        .padding(.top, 4)

                        controlsPanel
                            .padding(.horizontal, 12)
                    }
                    .padding(.bottom, 28)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationTitle(editing == nil ? "New Theme" : "Edit Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { cancel() }
                        .foregroundStyle(draftTheme.textColor)
                        .tint(draftTheme.textColor)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editing == nil ? "Create" : "Save") { save() }
                        .fontWeight(.semibold)
                        .foregroundStyle(draftTheme.textColor)
                        .tint(draftTheme.textColor)
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(draftTheme.preferredColorScheme, for: .navigationBar)
        }
        .environment(\.appTheme, draftTheme)
        .environment(\.font, draftTheme.fontChoice.font(.body))
        .environment(\.colorScheme, draftTheme.preferredColorScheme ?? baseScheme)
        .tint(draftTheme.textColor)
        .onChange(of: photoItem) { _, item in
            loadPhoto(item)
        }
        .interactiveDismissDisabled()
        .onDisappear {
            photoLoadTask?.cancel()
            if !didFinish {
                for fileName in stagedFileNames {
                    ThemeWallpaperFiles.remove(fileName)
                }
            }
        }
        .alert(
            "Delete “\(editing?.name ?? "this theme")”?",
            isPresented: $isConfirmingDelete
        ) {
            Button("Delete", role: .destructive) { deleteTheme() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Conversations using this theme will return to Glass. This can’t be undone.")
        }
    }

    // MARK: - Controls

    private var controlsPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("Name")
                TextField(
                    "Theme name",
                    text: $name,
                    prompt: Text("Theme name").foregroundStyle(draftTheme.mutedTextColor)
                )
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .foregroundStyle(draftTheme.textColor)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .onChange(of: name) { _, newValue in
                    if newValue.count > 28 {
                        name = String(newValue.prefix(28))
                    }
                }
                .accessibilityLabel("Theme name")
            }

            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("Font")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(ThemeFontChoice.allCases) { option in
                            let selected = option == fontChoice
                            Button {
                                UISelectionFeedbackGenerator().selectionChanged()
                                fontChoice = option
                            } label: {
                                Text(option.title)
                                    .font(option.font(.subheadline, weight: .semibold))
                                    .foregroundStyle(selected ? draftTheme.bubbleForegroundColor : draftTheme.textColor)
                                    .padding(.horizontal, 13)
                                    .frame(height: 36)
                                    .background {
                                        Capsule().fill(
                                            selected
                                                ? AnyShapeStyle(draftTheme.accentColor)
                                                : AnyShapeStyle(.ultraThinMaterial)
                                        )
                                    }
                                    .overlay {
                                        Capsule().strokeBorder(
                                            selected ? .clear : draftTheme.textColor.opacity(0.14),
                                            lineWidth: 0.7
                                        )
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(option.title) font")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                fieldLabel("Colors")
                VStack(spacing: 0) {
                    colorRow("Background", selection: $backgroundColor)
                    thinDivider
                    colorRow("Text", selection: $textColor)
                    thinDivider
                    colorRow("Bubbles", selection: $bubbleColor)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 3)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .accessibilityElement(children: .contain)

                Text("Bubble text switches between light and dark automatically for contrast.")
                    .themeFont(.caption)
                    .foregroundStyle(draftTheme.mutedTextColor)
                    .fixedSize(horizontal: false, vertical: true)
            }

            wallpaperSection

            if editing != nil {
                Button(role: .destructive) {
                    isConfirmingDelete = true
                } label: {
                    Text("Delete Theme")
                        .themeFont(.body, weight: .medium)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityLabel("Delete Theme")
            }

            Text("Custom themes stay on this iPhone and travel in Export Everything.")
                .themeFont(.caption)
                .foregroundStyle(draftTheme.mutedTextColor)
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(draftTheme.textColor.opacity(0.12), lineWidth: 0.7)
        }
    }

    private var wallpaperSection: some View {
        let theme = draftTheme
        let photoSelected = wallpaperChoice == .photo
        let photoName = currentPhotoFileName
        return VStack(alignment: .leading, spacing: 8) {
            fieldLabel("Wallpaper")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        wallpaperChoice = .none
                    } label: {
                        WallpaperOptionCard(
                            title: "None",
                            selected: wallpaperChoice == .none,
                            theme: theme,
                            kind: .none
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("No wallpaper")
                    .accessibilityAddTraits(wallpaperChoice == .none ? .isSelected : [])

                    PhotosPicker(selection: $photoItem, matching: .images) {
                        WallpaperOptionCard(
                            title: "Photo",
                            selected: photoSelected,
                            theme: theme,
                            kind: .photo(photoName)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Choose a photo wallpaper")
                    .accessibilityAddTraits(photoSelected ? .isSelected : [])

                    ForEach(ThemeWallpapers.all) { option in
                        let selected = wallpaperChoice == .bundled(option.id)
                        Button {
                            wallpaperChoice = .bundled(option.id)
                        } label: {
                            WallpaperOptionCard(
                                title: option.name,
                                selected: selected,
                                theme: theme,
                                kind: .bundled(option.id)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(option.name) wallpaper")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 2)
            }

            if isLoadingPhoto {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading photo…")
                        .themeFont(.footnote)
                        .foregroundStyle(theme.mutedTextColor)
                }
            }

            if let photoError {
                Text(photoError)
                    .themeFont(.footnote)
                    .foregroundStyle(.red)
            }

            if wallpaperChoice != .none {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Wallpaper wash")
                            .themeFont(.footnote, weight: .medium)
                            .foregroundStyle(theme.textColor)
                        Spacer(minLength: 0)
                        Text("\(Int((scrimOpacity * 100).rounded()))%")
                            .themeFont(.footnote)
                            .monospacedDigit()
                            .foregroundStyle(theme.mutedTextColor)
                    }
                    Slider(value: $scrimOpacity, in: 0...0.6, step: 0.02)
                        .tint(theme.accentColor)
                        .accessibilityLabel("Wallpaper wash")
                        .accessibilityValue("\(Int((scrimOpacity * 100).rounded())) percent")
                }
            }
        }
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .themeFont(.footnote, weight: .semibold)
            .foregroundStyle(draftTheme.mutedTextColor)
    }

    private var thinDivider: some View {
        Rectangle()
            .fill(draftTheme.textColor.opacity(0.10))
            .frame(height: 0.7)
    }

    private func colorRow(_ title: String, selection: Binding<Color>) -> some View {
        ColorPicker(title, selection: selection, supportsOpacity: false)
            .themeFont(.body)
            .foregroundStyle(draftTheme.textColor)
            .frame(minHeight: 46)
            .accessibilityLabel("\(title) color")
    }

    // MARK: - Photo, save, delete

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        photoLoadTask?.cancel()
        isLoadingPhoto = true
        photoError = nil
        photoLoadTask = Task { @MainActor in
            defer {
                if !Task.isCancelled {
                    isLoadingPhoto = false
                    photoItem = nil
                }
            }
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let processed = await Task.detached(priority: .userInitiated, operation: {
                      ImageFiles.process(data: data)
                  }).value else {
                if !Task.isCancelled {
                    photoError = "That photo couldn’t be loaded. Try another one."
                }
                return
            }
            guard !Task.isCancelled else { return }
            do {
                try ThemeWallpaperFiles.prepareDirectory()
                let fileName = ThemeWallpaperFiles.newFileName(extension: processed.fileExtension)
                let destination = ThemeWallpaperFiles.url(for: fileName)
                guard !Task.isCancelled else { return }
                try processed.data.write(to: destination, options: .atomic)
                ThemeWallpaperFiles.protect(destination)
                guard !Task.isCancelled else {
                    ThemeWallpaperFiles.remove(fileName)
                    return
                }
                stagedFileNames.insert(fileName)
                currentPhotoFileName = fileName
                wallpaperChoice = .photo
            } catch {
                if !Task.isCancelled {
                    photoError = "That photo couldn’t be saved. Try another one."
                }
            }
        }
    }

    private func save() {
        photoLoadTask?.cancel()
        photoLoadTask = nil
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmed.isEmpty ? (editing?.name ?? "My Theme") : String(trimmed.prefix(28))
        let bundled: String? = {
            if case .bundled(let wallpaper) = wallpaperChoice { return wallpaper }
            return nil
        }()
        let photo: String? = wallpaperChoice == .photo ? currentPhotoFileName : nil
        let hasWallpaper = bundled != nil || photo != nil

        let candidate = AppTheme(
            id: editing?.id ?? store.makeID(),
            name: finalName,
            emoji: editing?.emoji ?? "🎨",
            fontChoice: fontChoice,
            core: ThemeCore(
                background: backgroundColor.themeHSL,
                text: textColor.themeHSL,
                primary: bubbleColor.themeHSL
            ),
            backgroundImageName: bundled,
            scrimOpacity: hasWallpaper ? scrimOpacity : 0,
            backgroundPhotoFileName: photo
        )

        let saved = store.save(candidate, replacing: editing)
        if let photo {
            stagedFileNames.remove(photo)
        }
        for fileName in stagedFileNames {
            ThemeWallpaperFiles.remove(fileName)
        }
        stagedFileNames.removeAll()
        didFinish = true
        onSaved(saved)
        dismiss()
    }

    private func cancel() {
        photoLoadTask?.cancel()
        photoLoadTask = nil
        for fileName in stagedFileNames {
            ThemeWallpaperFiles.remove(fileName)
        }
        stagedFileNames.removeAll()
        didFinish = true
        dismiss()
    }

    private func deleteTheme() {
        guard let editing else { return }
        photoLoadTask?.cancel()
        photoLoadTask = nil
        store.delete(editing)
        for fileName in stagedFileNames {
            ThemeWallpaperFiles.remove(fileName)
        }
        stagedFileNames.removeAll()
        didFinish = true
        onDeleted(editing.id)
        dismiss()
    }
}

private extension Color {
    /// Converts a color picked in the system picker into the HSL values themes store.
    var themeHSL: HSLColor {
        let uiColor = UIColor(self)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        if uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            return HSLColor(red: Double(red), green: Double(green), blue: Double(blue))
        }
        var white: CGFloat = 0
        uiColor.getWhite(&white, alpha: &alpha)
        return HSLColor(red: Double(white), green: Double(white), blue: Double(white))
    }
}


/// A compact wallpaper choice card used in the custom theme editor.
private struct WallpaperOptionCard: View {
    enum Kind: Sendable {
        case none
        case bundled(String)
        case photo(String?)
    }

    let title: String
    let selected: Bool
    let theme: AppTheme
    let kind: Kind

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.ultraThinMaterial)

                switch kind {
                case .none:
                    Rectangle()
                        .fill(theme.backgroundColor)
                case .bundled(let name):
                    if let image = ThemeImages.image(named: name) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 74, height: 54)
                            .clipped()
                    }
                case .photo(let fileName):
                    if let image = ThemeWallpaperFiles.image(named: fileName) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 74, height: 54)
                            .clipped()
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(theme.textColor.opacity(0.8))
                    }
                }
            }
            .frame(width: 74, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        selected ? theme.textColor : theme.textColor.opacity(0.14),
                        lineWidth: selected ? 2.2 : 0.7
                    )
            }

            Text(title)
                .themeFont(.caption2, weight: .semibold)
                .foregroundStyle(selected ? theme.textColor : theme.mutedTextColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 78)
        }
        .contentShape(Rectangle())
    }
}
