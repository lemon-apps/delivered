import SwiftUI

/// A theme definition with its own miniature conversation preview. Wrapped in
/// the theme being previewed, so the card's font, bubble colour, default
/// backdrop glow and background all belong to that theme.
struct ThemeCardView: View {
    let theme: AppTheme
    let isActive: Bool
    var isCustom = false
    let onSelect: () -> Void
    var onEdit: (() -> Void)?

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Button(action: onSelect) {
                VStack(spacing: 0) {
                    HStack {
                        AvatarCircle(
                            name: "Delivered",
                            photoData: nil,
                            emoji: nil,
                            colorID: nil,
                            size: 26,
                            showsBorder: true
                        )
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.top, 10)

                    Spacer(minLength: 0)

                    HStack {
                        Spacer(minLength: 18)
                        Text("Thinking of you.")
                            .themeFont(.footnote, weight: .medium)
                            .foregroundStyle(Palette.onBubble)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(BubbleBackground())
                    }
                    .padding(.horizontal, 10)

                    Spacer(minLength: 0)

                    HStack {
                        Text(theme.name)
                            .themeFont(.caption2, weight: .semibold)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .glassEffect(.regular, in: .capsule)
                        Spacer(minLength: 0)
                        if isCustom {
                            Color.clear.frame(width: 26, height: 26)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 9)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 172)
                .background {
                    ThreadBackgroundView(
                        background: theme.background,
                        animated: false,
                        densityScale: 0.5,
                        maxFPS: 60
                    )
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(
                            isActive ? theme.bubbleChoice.base : Color.white.opacity(0.22),
                            lineWidth: isActive ? 3 : 1
                        )
                }
                .overlay(alignment: .topTrailing) {
                    if isActive {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 24, height: 24)
                            .background(theme.bubbleChoice.gradient, in: Circle())
                            .overlay {
                                Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.6)
                            }
                            .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                            .padding(8)
                    }
                }
                .shadow(color: .black.opacity(0.13), radius: 8, y: 3)
                .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityAddTraits(isActive ? [.isButton, .isSelected] : .isButton)
            .accessibilityHint(isActive ? "Currently applied" : "Applies this theme")

            if let onEdit {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 26, height: 26)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .padding(.trailing, 8)
                .padding(.bottom, 8)
                .accessibilityLabel("Edit \(theme.name)")
            }
        }
        .environment(\.appTheme, theme)
        .environment(\.font, theme.fontChoice.font(.body))
    }

    private var accessibilityLabel: String {
        var label = "\(theme.name) theme. \(theme.summary)."
        if isActive { label += " Applied." }
        return label
    }
}

struct ThemeBuilderRoute: Identifiable {
    let id = UUID()
    /// For a new theme this is the look to start from; for editing it is the theme.
    let theme: AppTheme
    let isNew: Bool
}

/// Ditto-inspired theme library: "My Themes" (the custom looks saved on this
/// iPhone) followed by "Presets" made for Delivered. Tapping a card applies
/// it immediately; + starts a new theme from the current look.
struct ThemesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var store

    @State private var builderRoute: ThemeBuilderRoute?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    myThemesSection
                    presetsSection
                    privacyNote
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
            .background {
                ThemeBackdropView()
                    .ignoresSafeArea()
            }
            .navigationTitle("Themes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.primary)
                        .tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        builderRoute = ThemeBuilderRoute(theme: store.activeTheme, isNew: true)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .accessibilityLabel("New Theme")
                }
            }
            .sheet(item: $builderRoute) { route in
                ThemeBuilderView(route: route)
                    .environment(store)
            }
        }
        .environment(\.appTheme, store.activeTheme)
        .environment(\.font, store.activeTheme.fontChoice.font(.body))
    }

    // MARK: - My Themes

    private var myThemesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("My Themes")

            if store.customThemes.isEmpty {
                Button {
                    builderRoute = ThemeBuilderRoute(theme: store.activeTheme, isNew: true)
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: "paintpalette")
                            .font(.system(size: 24, weight: .regular))
                            .foregroundStyle(store.activeTheme.bubbleChoice.base)
                        Text("Create your first theme")
                            .themeFont(.subheadline, weight: .semibold)
                            .foregroundStyle(.primary)
                        Text("Start from the look you’re wearing, then change the font, bubble color and background.")
                            .themeFont(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 22)
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(
                                Color.primary.opacity(0.16),
                                style: StrokeStyle(lineWidth: 1, dash: [5, 5])
                            )
                    }
                    .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Create your first theme")
            } else {
                LazyVGrid(columns: gridColumns, spacing: 12) {
                    ForEach(store.customThemes) { theme in
                        ThemeCardView(
                            theme: theme,
                            isActive: store.activeThemeID == theme.id,
                            isCustom: true,
                            onSelect: {
                                store.apply(theme)
                            },
                            onEdit: {
                                builderRoute = ThemeBuilderRoute(theme: theme, isNew: false)
                            }
                        )
                    }
                }
            }
        }
    }

    // MARK: - Presets

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Presets")
            Text("Tap a preset to wear it. Start from any look with + and save your own.")
                .themeFont(.footnote)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: gridColumns, spacing: 12) {
                ForEach(BuiltInThemes.all) { theme in
                    ThemeCardView(
                        theme: theme,
                        isActive: store.activeThemeID == theme.id,
                        onSelect: {
                            store.apply(theme)
                        }
                    )
                }
            }
        }
    }

    private var privacyNote: some View {
        Text("Themes change the font, bubble color and background across Delivered. They stay on this iPhone and are included in Export Everything.")
            .themeFont(.footnote)
            .foregroundStyle(.secondary)
            .padding(.top, 2)
    }

    private var gridColumns: [GridItem] {
        [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12),
        ]
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .themeFont(.headline)
            .foregroundStyle(.primary)
    }
}
