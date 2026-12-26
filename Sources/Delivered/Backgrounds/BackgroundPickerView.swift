import PhotosUI
import SwiftUI
import UIKit

private enum BackgroundTab: Hashable {
    case looks
    case color
    case photo
}

/// The hue, gradient and tone inputs for a custom colour background.
private struct ColorControls: Equatable {
    var hue: Double
    var gradient: Double
    var tone: Double

    init(background: ThreadBackground?) {
        if let background, background.kind == .color {
            hue = background.hue
            gradient = background.gradient
            tone = background.tone
        } else {
            hue = 0.60
            gradient = 0.55
            tone = 0.45
        }
    }

    var background: ThreadBackground {
        .color(hue: hue, gradient: gradient, tone: tone)
    }
}

/// Full picker for a thread's background: Looks (the standard backdrop plus
/// the live looks — room here for static themed looks later), Color (one hue
/// slider, Flat → Rich, Light → Dark), and Photo (library image with dim and
/// blur).
struct BackgroundPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appTheme) private var theme
    @Binding private var draft: BackgroundDraft
    private let person: BackgroundPreviewPerson
    private let avatarHue: Double?
    private let previewTheme: AppTheme?

    @State private var local: BackgroundDraft
    @State private var tab: BackgroundTab
    @State private var controls: ColorControls
    @State private var photoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var photoError: String?

    init(draft: Binding<BackgroundDraft>, person: BackgroundPreviewPerson, previewTheme: AppTheme? = nil) {
        self._draft = draft
        self.person = person
        self.previewTheme = previewTheme
        let initial = draft.wrappedValue
        self.avatarHue = AvatarHueMatch.hue(for: person)
        self._local = State(initialValue: initial)
        self._controls = State(initialValue: ColorControls(background: initial.background))
        let initialTab: BackgroundTab
        switch initial.background?.kind {
        case .color: initialTab = .color
        case .photo: initialTab = .photo
        default: initialTab = .looks // the standard backdrop and the live looks
        }
        self._tab = State(initialValue: initialTab)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    previewCard

                    Picker("Background type", selection: $tab) {
                        Text("Looks").tag(BackgroundTab.looks)
                        Text("Color").tag(BackgroundTab.color)
                        Text("Photo").tag(BackgroundTab.photo)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .accessibilityLabel("Background type")

                    switch tab {
                    case .looks:
                        looksTab
                    case .color:
                        colorTab
                    case .photo:
                        photoTab
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
            .background(DeliveredBackground())
            .navigationTitle("Background")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { commit() }
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                        .tint(.primary)
                }
            }
            .onChange(of: photoItem) { _, item in
                loadPhoto(item)
            }
        }
    }

    // MARK: - Preview

    private var previewCard: some View {
        ThreadBackgroundPreview(
            background: local.background,
            stagedPhotoData: local.photoData,
            stagedPhotoID: local.photoID,
            person: person,
            previewTheme: previewTheme
        )
        .frame(height: 216)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
        .padding(.horizontal, 16)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview: \(previewDescription)")
    }

    private var previewDescription: String {
        guard let background = local.background else { return "Default background" }
        switch background.kind {
        case .color:
            return "Custom color background"
        case .motion:
            return "\(background.effect?.title ?? "Live") live background"
        case .photo:
            return "Photo background"
        }
    }

    // MARK: - Looks tab

    /// The standard backdrop first, then the live looks. The tab is
    /// deliberately generic ("Looks") so static themed looks — a candy cane,
    /// say — can join this grid later without motion.
    private var looksTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12),
                ],
                spacing: 12
            ) {
                defaultCard
                ForEach(MotionEffect.ordered()) { effect in
                    motionCard(effect)
                }
            }

            Text("Live looks pause when you leave the app and become still with Reduce Motion.")
                .themeFont(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .padding(.top, 2)
        }
        .padding(.horizontal, 16)
    }

    private var defaultCard: some View {
        let selected = local.background == nil
        return Button {
            setNonPhotoBackground(nil)
        } label: {
            ZStack(alignment: .bottomLeading) {
                ThreadBackgroundView(background: nil, animated: false)

                Text("Default")
                    .themeFont(.subheadline, weight: .semibold)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: .capsule)
                    .padding(10)
            }
            .frame(height: 156)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        selected ? Color.white.opacity(0.95) : Color.white.opacity(0.22),
                        lineWidth: selected ? 3 : 1
                    )
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, theme.bubbleChoice.base)
                        .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                        .padding(9)
                }
            }
            .shadow(color: .black.opacity(0.12), radius: 7, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Default background")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func motionCard(_ effect: MotionEffect) -> some View {
        let selected = local.background?.kind == .motion
            && local.background?.effectID == effect.rawValue
        let inSeason = MotionEffect.isInSeason(effect)
        return Button {
            setNonPhotoBackground(.motion(effect))
        } label: {
            ZStack(alignment: .bottomLeading) {
                ThreadBackgroundView(
                    background: .motion(effect),
                    densityScale: 0.5,
                    maxFPS: 30
                )

                Text(effect.title)
                    .themeFont(.subheadline, weight: .semibold)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .glassEffect(.regular, in: .capsule)
                    .padding(10)
            }
            .frame(height: 156)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        selected ? Color.white.opacity(0.95) : Color.white.opacity(0.22),
                        lineWidth: selected ? 3 : 1
                    )
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, theme.bubbleChoice.base)
                        .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                        .padding(9)
                }
            }
            .overlay(alignment: .topLeading) {
                Text(inSeason ? "Live · In season" : "Live")
                    .themeFont(.caption2, weight: .semibold)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .glassEffect(.regular, in: .capsule)
                    .padding(9)
            }
            .shadow(color: .black.opacity(0.12), radius: 7, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(effect.title) background")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Color tab

    private var colorTab: some View {
        customColorCard
            .padding(.horizontal, 16)
    }

    private var customColorCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 8) {
                Text("Color")
                    .themeFont(.subheadline, weight: .semibold)
                Spacer(minLength: 8)
                Button {
                    matchAvatar()
                } label: {
                    Label("Match Avatar", systemImage: "eyedropper")
                        .themeFont(.caption, weight: .semibold)
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(avatarHue == nil)
                .opacity(avatarHue == nil ? 0.4 : 1)
                .accessibilityLabel("Match avatar color")
                .accessibilityHint("Sets the hue from this person's avatar")
            }

            HueSlider(hue: Binding(
                get: { controls.hue },
                set: { newValue in
                    controls.hue = ThreadBackground.wrapHue(newValue)
                    applyControls()
                }
            ))

            VStack(spacing: 14) {
                moodSlider(
                    title: "Gradient",
                    valueLabel: gradientLabel,
                    value: Binding(
                        get: { controls.gradient },
                        set: { newValue in
                            controls.gradient = newValue
                            applyControls()
                        }
                    )
                )
                moodSlider(
                    title: "Light ↔ Dark",
                    valueLabel: toneLabel,
                    value: Binding(
                        get: { controls.tone },
                        set: { newValue in
                            controls.tone = newValue
                            applyControls()
                        }
                    )
                )
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func moodSlider(
        title: String,
        valueLabel: String,
        value: Binding<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .themeFont(.caption, weight: .semibold)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(valueLabel)
                    .themeFont(.caption, weight: .medium)
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: 0...1)
                .tint(Color(hue: ThreadBackground.wrapHue(controls.hue), saturation: 0.62, brightness: 0.95))
                .accessibilityLabel(title)
                .accessibilityValue(valueLabel)
        }
    }

    private var gradientLabel: String {
        if controls.gradient < 0.34 { return "Flat" }
        if controls.gradient < 0.67 { return "Soft" }
        return "Rich"
    }

    private var toneLabel: String {
        if controls.tone < 0.34 { return "Light" }
        if controls.tone < 0.67 { return "Medium" }
        return "Dark"
    }

    private func applyControls() {
        setNonPhotoBackground(controls.background)
    }

    private func matchAvatar() {
        guard let avatarHue else { return }
        controls.hue = avatarHue
        applyControls()
    }

    // MARK: - Photo tab

    private var photoTab: some View {
        let hasPhoto = local.background?.kind == .photo && local.hasPhoto
        return VStack(spacing: 14) {
            VStack(spacing: 12) {
                if hasPhoto {
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Label("Change Photo", systemImage: "photo.on.rectangle")
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)

                    Button("Remove Photo", role: .destructive) {
                        removePhoto()
                    }
                    .themeFont(.subheadline)
                    .buttonStyle(.plain)
                } else {
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Label("Choose Photo", systemImage: "photo.on.rectangle")
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)

                    Text("Pick a photo from your library. It stays on this iPhone.")
                        .themeFont(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if isLoadingPhoto {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading photo…")
                            .themeFont(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if let photoError {
                    Text(photoError)
                        .themeFont(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            if hasPhoto {
                VStack(spacing: 14) {
                    moodSlider(
                        title: "Dim",
                        valueLabel: "\(Int((photoDim * 100).rounded()))%",
                        value: Binding(
                            get: { photoDim },
                            set: { setPhotoDim($0) }
                        )
                    )
                    moodSlider(
                        title: "Blur",
                        valueLabel: blurLabel,
                        value: Binding(
                            get: { photoBlur },
                            set: { setPhotoBlur($0) }
                        )
                    )
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
        }
        .padding(.horizontal, 16)
    }

    private var photoDim: Double {
        guard let background = local.background, background.kind == .photo else { return 0.25 }
        return background.photoDim
    }

    private var photoBlur: Double {
        guard let background = local.background, background.kind == .photo else { return 0 }
        return background.photoBlur
    }

    private var blurLabel: String {
        let value = Int(photoBlur.rounded())
        return value == 0 ? "Off" : "\(value)"
    }

    private func setPhotoDim(_ value: Double) {
        guard var background = local.background, background.kind == .photo else { return }
        background.photoDim = min(max(value, 0), 0.70)
        local.background = background
    }

    private func setPhotoBlur(_ value: Double) {
        guard var background = local.background, background.kind == .photo else { return }
        background.photoBlur = min(max(value, 0), 24)
        local.background = background
    }

    private func removePhoto() {
        local.background = nil
        local.photoData = nil
        local.photoID = nil
        local.photoChanged = true
        photoError = nil
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        isLoadingPhoto = true
        photoError = nil
        Task { @MainActor in
            defer {
                isLoadingPhoto = false
                photoItem = nil
            }
            guard let raw = try? await item.loadTransferable(type: Data.self) else {
                photoError = "That photo couldn’t be loaded. Try another one."
                return
            }
            let processed = await Task.detached(priority: .userInitiated) {
                BackgroundFiles.process(raw)
            }.value
            guard let processed else {
                photoError = "That photo couldn’t be loaded. Try another one."
                return
            }
            local.photoData = processed
            local.photoID = UUID()
            local.photoChanged = true
            if local.background?.kind != .photo {
                local.background = .photo()
            }
        }
    }

    // MARK: - Shared changes

    /// Choosing anything other than a photo drops the staged photo bytes so the
    /// Photo tab shows a clean "Choose Photo" state when revisited.
    private func setNonPhotoBackground(_ background: ThreadBackground?) {
        local.background = background
        local.photoData = nil
        local.photoID = nil
        photoError = nil
    }

    private func commit() {
        var final = local
        if final.background?.kind != .photo {
            final.photoData = nil
            final.photoID = nil
        }
        draft = final
        dismiss()
    }
}

// MARK: - Hue slider

/// A single rainbow track with a hue-tinted thumb. Drag anywhere to pick a hue.
private struct HueSlider: View {
    @Binding var hue: Double

    private let spectrum: [Color] = stride(from: 0.0, through: 1.0, by: 1.0 / 12.0).map { position in
        Color(hue: position, saturation: 0.72, brightness: 1.0)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let thumb: CGFloat = 30
            let travel = max(width - thumb, 1)
            let offset = min(max(CGFloat(hue) * width - thumb / 2, 0), travel)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient(colors: spectrum, startPoint: .leading, endPoint: .trailing))
                    .frame(height: 24)
                    .overlay {
                        Capsule().strokeBorder(.black.opacity(0.08), lineWidth: 0.5)
                    }

                Circle()
                    .fill(Color(
                        hue: ThreadBackground.wrapHue(hue),
                        saturation: 0.72,
                        brightness: 1.0
                    ))
                    .frame(width: thumb, height: thumb)
                    .overlay {
                        Circle().strokeBorder(.white, lineWidth: 3)
                    }
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
                    .offset(x: offset)
            }
            .frame(width: width, height: 34)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let fraction = min(max(value.location.x / width, 0), 1)
                        hue = Double(fraction)
                    }
            )
        }
        .frame(height: 34)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hue")
        .accessibilityValue("\(Int((ThreadBackground.wrapHue(hue) * 360).rounded())) degrees")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                hue = ThreadBackground.wrapHue(hue + 0.02)
            case .decrement:
                hue = ThreadBackground.wrapHue(hue - 0.02)
            @unknown default:
                break
            }
        }
    }
}
