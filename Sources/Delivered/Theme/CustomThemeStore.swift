import Foundation
import Observation

/// Custom Ditto-style conversation themes created on this iPhone. Stored as
/// one JSON blob in UserDefaults; their photo wallpapers live in
/// `ThemeWallpaperFiles`. No accounts, no sync, no network.
@MainActor
@Observable
final class CustomThemeStore {
    static let shared = CustomThemeStore()

    private static let storageKey = "delivered.customThemes.v1"

    private(set) var themes: [AppTheme] = []

    private init() {
        load()
    }

    func theme(id: String) -> AppTheme? {
        themes.first { $0.id == id }
    }

    func makeID() -> String {
        AppTheme.customPrefix + UUID().uuidString
    }

    /// Adds or updates a custom theme, removes a replaced wallpaper when no
    /// theme uses it anymore, and persists the library.
    @discardableResult
    func save(_ draft: AppTheme, replacing previous: AppTheme?) -> AppTheme {
        var cleaned = draft
        if let previous {
            cleaned.id = previous.id
        } else if !cleaned.isCustom
                    || cleaned.id.count <= AppTheme.customPrefix.count
                    || themes.contains(where: { $0.id == cleaned.id }) {
            cleaned.id = makeID()
        }
        cleaned = normalized(cleaned)

        if let index = themes.firstIndex(where: { $0.id == cleaned.id }) {
            themes[index] = cleaned
        } else {
            themes.append(cleaned)
        }

        removePhotoIfUnused(previous?.backgroundPhotoFileName, keeping: cleaned.backgroundPhotoFileName)
        persist()
        return cleaned
    }

    func delete(_ theme: AppTheme) {
        guard theme.isCustom else { return }
        themes.removeAll { $0.id == theme.id }
        removePhotoIfUnused(theme.backgroundPhotoFileName, keeping: nil)
        persist()
    }

    /// Additive import from Export Everything; never overwrites an existing theme.
    func restore(_ theme: AppTheme) {
        guard theme.isCustom, theme.core != nil,
              !themes.contains(where: { $0.id == theme.id }) else { return }
        themes.append(normalized(theme))
        persist()
    }

    // MARK: - Persistence

    private func normalized(_ theme: AppTheme) -> AppTheme {
        var copy = theme
        let trimmed = copy.name.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.name = trimmed.isEmpty ? "My Theme" : String(trimmed.prefix(28))
        if copy.emoji.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            copy.emoji = "🎨"
        }
        copy.scrimOpacity = min(max(copy.scrimOpacity, 0), 0.7)
        if copy.backgroundPhotoFileName != nil {
            copy.backgroundImageName = nil
        }
        return copy
    }

    private func removePhotoIfUnused(_ name: String?, keeping kept: String?) {
        guard let name, name != kept else { return }
        guard !themes.contains(where: { $0.backgroundPhotoFileName == name }) else { return }
        ThemeWallpaperFiles.remove(name)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let stored = try? JSONDecoder().decode([AppTheme].self, from: data) else {
            return
        }
        var loaded: [AppTheme] = []
        for raw in stored where raw.isCustom && raw.core != nil {
            guard !loaded.contains(where: { $0.id == raw.id }) else { continue }
            var theme = normalized(raw)
            if let photo = theme.backgroundPhotoFileName, !ThemeWallpaperFiles.exists(photo) {
                theme.backgroundPhotoFileName = nil
            }
            loaded.append(theme)
        }
        themes = loaded
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(themes) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
