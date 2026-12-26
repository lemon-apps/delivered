import SwiftUI
import UIKit

/// Full-sheet live picker for one conversation's theme. The selected theme
/// paints the whole sheet — wallpaper, font and colours — and the sample
/// thread updates as you tap through Glass and the Ditto presets.
struct ThemePickerView: View {
    @Binding var selection: String
    let personName: String
    let photoData: Data?
    let emoji: String?
    let colorID: String?
    /// The device's real light/dark appearance, used when Glass is selected.
    let baseScheme: ColorScheme

    @Environment(\.dismiss) private var dismiss
    @Environment(CustomThemeStore.self) private var customStore

    @State private var builderRoute: ThemeBuilderRoute?

    private var theme: AppTheme {
        customStore.theme(id: selection) ?? AppTheme.theme(id: selection)
    }

    /// Glass first, then the person's own themes, then the Ditto presets.
    private var pickerThemes: [AppTheme] {
        [AppTheme.glass] + customStore.themes + AppTheme.all.filter { !$0.isGlass }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ConversationBackdropView(theme: theme, scrimBoost: 0.10)

                VStack(spacing: 0) {
                    ThemeThreadPreview(
                        name: personName,
                        photoData: photoData,
                        emoji: emoji,
                        colorID: colorID
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 2)
                    .padding(.bottom, 8)

                    Spacer(minLength: 4)

                    bottomPanel
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                }
            }
            .navigationTitle("Conversation Theme")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(theme.isGlass ? Palette.bubble : theme.textColor)
                        .accessibilityLabel("Done choosing theme")
                }
            }
        }
        .environment(\.appTheme, theme)
        .environment(\.font, theme.fontChoice.font(.body))
        .environment(\.colorScheme, theme.preferredColorScheme ?? baseScheme)
        .tint(theme.isGlass ? Palette.bubble : theme.textColor)
        .fullScreenCover(item: $builderRoute) { route in
            ThemeBuilderView(
                editing: route.editing,
                seed: route.editing == nil && !theme.isGlass ? theme : nil,
                personName: personName,
                photoData: photoData,
                emoji: emoji,
                colorID: colorID,
                baseScheme: baseScheme,
                onSaved: { saved in
                    selection = saved.id
                },
                onDeleted: { deletedID in
                    if selection == deletedID {
                        selection = AppTheme.glassID
                    }
                }
            )
            .environment(customStore)
        }
        .onAppear {
            if theme.fontChoice.isBundled {
                ThemeFontRegistry.registerIfNeeded()
            }
            // A deleted custom theme falls back to Glass cleanly.
            if selection != theme.id {
                selection = theme.id
            }
        }
    }

    private var bottomPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text(theme.name)
                    .themeFont(.title3, weight: .semibold)
                    .foregroundStyle(theme.textColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 0)

                Button {
                    builderRoute = ThemeBuilderRoute()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                        Text("New")
                            .themeFont(.footnote, weight: .semibold)
                    }
                    .foregroundStyle(theme.textColor)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Create custom theme")
                .accessibilityHint("Opens the theme editor")
            }

            Text(panelDescription)
                .themeFont(.footnote)
                .foregroundStyle(theme.mutedTextColor)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(pickerThemes) { option in
                            ThemeChoiceCard(
                                option: option,
                                isSelected: option.id == theme.id,
                                currentTheme: theme,
                                onEdit: option.isCustom ? {
                                    builderRoute = ThemeBuilderRoute(editing: option)
                                } : nil
                            ) {
                                UISelectionFeedbackGenerator().selectionChanged()
                                withAnimation(.snappy(duration: 0.28)) {
                                    selection = option.id
                                }
                            }
                            .id(option.id)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 4)
                }
                .onAppear {
                    DispatchQueue.main.async {
                        proxy.scrollTo(selection, anchor: .center)
                    }
                }
                .onChange(of: selection) { _, newID in
                    withAnimation(.snappy(duration: 0.28)) {
                        proxy.scrollTo(newID, anchor: .center)
                    }
                }
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(theme.textColor.opacity(0.12), lineWidth: 0.7)
        }
    }

    private var panelDescription: String {
        if theme.isGlass {
            return "The original iOS glass look. Every conversation starts here."
        }
        if theme.isCustom {
            return "Custom theme · \(theme.fontChoice.title) · \(theme.isDark ? "Dark" : "Light")"
        }
        return "\(theme.fontChoice.title) · \(theme.isDark ? "Dark" : "Light") · Ported from Ditto"
    }
}

/// A miniature of the conversation wearing the selected theme: header,
/// transcript panel, sent bubble, todo bubble, and floating composer.
struct ThemeThreadPreview: View {
    let name: String
    let photoData: Data?
    let emoji: String?
    let colorID: String?

    @Environment(\.appTheme) private var theme

    private var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Someone" : trimmed
    }

    var body: some View {
        VStack(spacing: 8) {
            VStack(spacing: 2) {
                AvatarCircle(
                    name: displayName,
                    photoData: photoData,
                    emoji: emoji,
                    colorID: colorID,
                    size: 46,
                    showsBorder: false
                )
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)

                HStack(spacing: 3) {
                    Text(displayName)
                        .themeFont(.caption2, weight: .semibold)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(theme.mutedTextColor)
                }
                .foregroundStyle(theme.textColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .glassEffect(.regular, in: .capsule)
            }

            VStack(alignment: .trailing, spacing: 7) {
                HStack {
                    Text("I hope you’re proud of me. Talk soon.")
                        .themeFont(.subheadline)
                        .foregroundStyle(theme.textColor)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    Spacer(minLength: 24)
                }

                HStack {
                    Spacer(minLength: 24)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("Thinking of you.")
                            .themeFont(.body)
                            .foregroundStyle(theme.bubbleForegroundColor)
                            .multilineTextAlignment(.leading)
                        Text("9:41")
                            .themeFont(.caption2)
                            .foregroundStyle(theme.bubbleForegroundColor.opacity(0.78))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(BubbleBackground())
                }

                HStack {
                    Spacer(minLength: 16)
                    VStack(alignment: .leading, spacing: 3) {
                        previewTodo("Water the plants", done: true)
                        previewTodo("Call Mom", done: false)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(BubbleBackground())
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(theme.textColor)
                    .frame(width: 34, height: 34)
                    .glassEffect(.regular, in: .circle)

                HStack(spacing: 0) {
                    Text("Message")
                        .themeFont(.body)
                        .foregroundStyle(theme.mutedTextColor)
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(theme.bubbleForegroundColor)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(theme.accentGradient))
                        .overlay {
                            Circle().strokeBorder(.white.opacity(0.24), lineWidth: 0.6)
                        }
                }
                .padding(.leading, 15)
                .padding(.trailing, 6)
                .frame(height: 38)
                .glassEffect(.regular, in: .capsule)
            }
        }
    }

    private func previewTodo(_ text: String, done: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.bubbleForegroundColor.opacity(done ? 0.95 : 0.75))
            Text(text)
                .themeFont(.subheadline)
                .strikethrough(done, color: theme.bubbleForegroundColor.opacity(0.8))
                .foregroundStyle(theme.bubbleForegroundColor.opacity(done ? 0.62 : 1))
        }
    }
}

/// One card in the horizontal theme strip. Custom themes get a pencil badge
/// that opens the editor.
private struct ThemeChoiceCard: View {
    let option: AppTheme
    let isSelected: Bool
    let currentTheme: AppTheme
    let onEdit: (() -> Void)?
    let action: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Button(action: action) {
                VStack(spacing: 5) {
                    ZStack(alignment: .topTrailing) {
                        ThemeSwatch(theme: option, cornerRadius: 13)
                            .frame(width: 88, height: 62)

                        if isSelected {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(currentTheme.bubbleForegroundColor)
                                .frame(width: 18, height: 18)
                                .background(Circle().fill(currentTheme.accentColor))
                                .overlay {
                                    Circle().strokeBorder(.white.opacity(0.5), lineWidth: 0.6)
                                }
                                .padding(4)
                        }
                    }

                    Text(option.name)
                        .font(currentTheme.fontChoice.font(.caption2, weight: .semibold))
                        .foregroundStyle(currentTheme.textColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(6)
                .frame(width: 100)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(
                            isSelected
                                ? (currentTheme.isGlass ? currentTheme.accentColor : currentTheme.textColor)
                                : currentTheme.textColor.opacity(0.14),
                            lineWidth: isSelected ? 2.2 : 0.7
                        )
                }
                .scaleEffect(isSelected ? 1.02 : 1)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(option.name) theme")
            .accessibilityValue(option.accessibilitySummary + (isSelected ? ". Selected" : ""))
            .accessibilityHint("Applies to this conversation")
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)

            if let onEdit, option.isCustom {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(currentTheme.bubbleForegroundColor)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(currentTheme.accentColor))
                        .overlay {
                            Circle().strokeBorder(.white.opacity(0.5), lineWidth: 0.6)
                        }
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel("Edit \(option.name)")
                .accessibilityHint("Opens the theme editor")
            }
        }
    }
}

private struct ThemeBuilderRoute: Identifiable {
    let id = UUID()
    var editing: AppTheme? = nil
}
