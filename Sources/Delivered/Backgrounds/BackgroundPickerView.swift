import PhotosUI
import SwiftUI
import UIKit

private enum BackgroundTab: Hashable {
    case colors
    case motion
    case photo
}

/// The hue, finish and mood inputs for a custom colour background.
private struct ColorControls: Equatable {
    var hue: Double
    var finish: BackgroundFinish
    var depth: Double
    var vibrance: Double

    init(background: ThreadBackground?) {
        if let background, background.kind == .color {
            hue = background.hue
            finish = background.finish
            depth = background.depth
            vibrance = background.vibrance
        } else {
            hue = 0.60
            finish = .glow
            depth = 0.45
            vibrance = 0.50
        }
    }

    var background: ThreadBackground {
        .color(hue: hue, finish: finish, depth: depth, vibrance: vibrance)
    }
}

private struct BackgroundPreset: Identifiable {
    let id: String
    let name: String
    let background: ThreadBackground?

    static let all: [BackgroundPreset] = [
        .init(id: "default", name: "Default", background: nil),
        .init(id: "midnight", name: "Midnight", background: .color(hue: 0.65, finish: .fade, depth: 0.80, vibrance: 0.62)),
        .init(id: "dusk", name: "Dusk", background: .color(hue: 0.78, finish: .dusk, depth: 0.56, vibrance: 0.64)),
        .init(id: "sunrise", name: "Sunrise", background: .color(hue: 0.07, finish: .mesh, depth: 0.38, vibrance: 0.78)),
        .init(id: "ocean", name: "Ocean", background: .color(hue: 0.53, finish: .fade, depth: 0.55, vibrance: 0.72)),
        .init(id: "sage", name: "Sage", background: .color(hue: 0.33, finish: .mist, depth: 0.42, vibrance: 0.42)),
        .init(id: "lavender", name: "Lavender", background: .color(hue: 0.75, finish: .mist, depth: 0.32, vibrance: 0.58)),
        .init(id: "sand", name: "Sand", background: .color(hue: 0.09, finish: .fade, depth: 0.28, vibrance: 0.38)),
        .init(id: "blossom", name: "Blossom", background: .color(hue: 0.95, finish: .mesh, depth: 0.35, vibrance: 0.64)),
        .init(id: "graphite", name: "Graphite", background: .color(hue: 0.60, finish: .mesh, depth: 0.62, vibrance: 0.06)),
    ]
}

/// Full picker for a thread's background: Color (presets + one hue slider,
/// five finish chips, two mood sliders), Motion (living backgrounds) and
/// Photo (library image with dim and blur).
struct BackgroundPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding private var draft: BackgroundDraft
    private let person: BackgroundPreviewPerson
    private let avatarHue: Double?

    @State private var local: BackgroundDraft
    @State private var tab: BackgroundTab
    @State private var controls: ColorControls
    @State private var photoItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var photoError: String?

    init(draft: Binding<BackgroundDraft>, person: BackgroundPreviewPerson) {
        self._draft = draft
        self.person = person
        let initial = draft.wrappedValue
        self.avatarHue = AvatarHueMatch.hue(for: person)
        self._local = State(initialValue: initial)
        self._controls = State(initialValue: ColorControls(background: initial.background))
        let initialTab: BackgroundTab
        switch initial.background?.kind {
        case .motion: initialTab = .motion
        case .photo: initialTab = .photo
        default: initialTab = .colors
        }
        self._tab = State(initialValue: initialTab)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    previewCard

                    Picker("Background type", selection: $tab) {
                        Text("Colors").tag(BackgroundTab.colors)
                        Text("Motion").tag(BackgroundTab.motion)
                        Text("Photo").tag(BackgroundTab.photo)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 16)
                    .accessibilityLabel("Background type")

                    switch tab {
                    case .colors:
                        colorsTab
                    case .motion:
                        motionTab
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
            person: person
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
            return "\(background.finish.title) color background"
        case .motion:
            return "\(background.effect?.title ?? "Animated") animated background"
        case .photo:
            return "Photo background"
        }
    }

    // MARK: - Colors tab

    private var colorsTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                sectionHeader("Quick Looks")
                    .padding(.horizontal, 18)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(BackgroundPreset.all) { preset in
                            presetTile(preset)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
            }
            customColorCard
                .padding(.horizontal, 16)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.secondary)
    }

    private func presetTile(_ preset: BackgroundPreset) -> some View {
        let selected = local.background == preset.background
        return Button {
            selectPreset(preset)
        } label: {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    ThreadBackgroundView(background: preset.background, animated: false)
                        .frame(width: 72, height: 94)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    selected ? Palette.bubble : Color.white.opacity(0.30),
                                    lineWidth: selected ? 2.5 : 1
                                )
                        }
                        .shadow(color: .black.opacity(0.10), radius: 4, y: 2)

                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 19, weight: .semibold))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Palette.bubble)
                            .shadow(color: .black.opacity(0.20), radius: 2, y: 1)
                            .offset(x: 6, y: -6)
                    }
                }
                .frame(width: 72, height: 94)

                Text(preset.name)
                    .font(.caption2.weight(selected ? .semibold : .regular))
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
            }
            .frame(width: 80)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(preset.name) background")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func selectPreset(_ preset: BackgroundPreset) {
        if let background = preset.background {
            controls = ColorControls(background: background)
        } else {
            controls = ColorControls(background: nil)
        }
        setNonPhotoBackground(preset.background)
    }

    private var customColorCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 8) {
                Text("Custom Color")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Button {
                    matchAvatar()
                } label: {
                    Label("Match Avatar", systemImage: "eyedropper")
                        .font(.caption.weight(.semibold))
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

            VStack(alignment: .leading, spacing: 8) {
                Text("Finish")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach(BackgroundFinish.allCases) { finish in
                        finishChip(finish)
                    }
                }
            }

            VStack(spacing: 14) {
                moodSlider(
                    title: "Depth",
                    valueLabel: depthLabel,
                    value: Binding(
                        get: { controls.depth },
                        set: { newValue in
                            controls.depth = newValue
                            applyControls()
                        }
                    )
                )
                moodSlider(
                    title: "Calm ↔ Vivid",
                    valueLabel: vibranceLabel,
                    value: Binding(
                        get: { controls.vibrance },
                        set: { newValue in
                            controls.vibrance = newValue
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

    private func finishChip(_ finish: BackgroundFinish) -> some View {
        let selected = controls.finish == finish
        return Button {
            controls.finish = finish
            applyControls()
        } label: {
            HStack(spacing: 4) {
                ThreadBackgroundView(
                    background: .color(
                        hue: controls.hue,
                        finish: finish,
                        depth: controls.depth,
                        vibrance: controls.vibrance
                    ),
                    animated: false
                )
                .frame(width: 15, height: 15)
                .clipShape(Circle())
                .overlay {
                    Circle().strokeBorder(.white.opacity(0.5), lineWidth: 0.5)
                }

                Text(finish.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(selected ? .primary : .secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(
                selected ? Palette.bubble.opacity(0.20) : Color.primary.opacity(0.05),
                in: Capsule()
            )
            .overlay {
                Capsule()
                    .strokeBorder(selected ? Palette.bubble.opacity(0.75) : .clear, lineWidth: 1.2)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(finish.title) finish")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func moodSlider(
        title: String,
        valueLabel: String,
        value: Binding<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(valueLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: 0...1)
                .tint(Color(hue: ThreadBackground.wrapHue(controls.hue), saturation: 0.62, brightness: 0.95))
                .accessibilityLabel(title)
                .accessibilityValue(valueLabel)
        }
    }

    private var depthLabel: String {
        if controls.depth < 0.34 { return "Airy" }
        if controls.depth < 0.67 { return "Balanced" }
        return "Deep"
    }

    private var vibranceLabel: String {
        if controls.vibrance < 0.34 { return "Calm" }
        if controls.vibrance < 0.67 { return "Balanced" }
        return "Vivid"
    }

    private func applyControls() {
        setNonPhotoBackground(controls.background)
    }

    private func matchAvatar() {
        guard let avatarHue else { return }
        controls.hue = avatarHue
        applyControls()
    }

    // MARK: - Motion tab

    private var motionTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12),
                ],
                spacing: 12
            ) {
                ForEach(MotionEffect.ordered()) { effect in
                    motionCard(effect)
                }
            }

            Text("Living backgrounds pause when you leave the app and become still with Reduce Motion.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
                .padding(.top, 2)
        }
        .padding(.horizontal, 16)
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
                    maxFPS: 20
                )

                Text(effect.title)
                    .font(.subheadline.weight(.semibold))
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
                        .foregroundStyle(.white, Palette.bubble)
                        .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                        .padding(9)
                }
            }
            .overlay(alignment: .topLeading) {
                if inSeason {
                    Text("In season")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .glassEffect(.regular, in: .capsule)
                        .padding(9)
                }
            }
            .shadow(color: .black.opacity(0.12), radius: 7, y: 3)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(effect.title) background")
        .accessibilityAddTraits(selected ? .isSelected : [])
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
                    .font(.subheadline)
                    .buttonStyle(.plain)
                } else {
                    PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                        Label("Choose Photo", systemImage: "photo.on.rectangle")
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.glass)
                    .tint(.primary)

                    Text("Pick a photo from your library. It stays on this iPhone.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                if isLoadingPhoto {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading photo…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                if let photoError {
                    Text(photoError)
                        .font(.footnote)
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
