import Foundation
import Observation

/// The themes saved on this iPhone and which one is active. Stored as one
/// small JSON blob in UserDefaults — no accounts, no sync, no network.
@MainActor
@Observable
final class ThemeStore {
    static let shared = ThemeStore()

    private static let storageKey = "delivered.themes.v1"

    private struct Stored: Codable {
        var version = 1
        var custom: [AppTheme]
        var activeID: String
    }

    private(set) var customThemes: [AppTheme] = []
    private(set) var activeThemeID: String = BuiltInThemes.defaultTheme.id

    var activeTheme: AppTheme {
        if let custom = customThemes.first(where: { $0.id == activeThemeID }) {
            return custom
        }
        return BuiltInThemes.theme(id: activeThemeID) ?? BuiltInThemes.defaultTheme
    }

    private init() {
        load()
    }

    func theme(id: String) -> AppTheme? {
        if let custom = customThemes.first(where: { $0.id == id }) { return custom }
        return BuiltInThemes.theme(id: id)
    }

    func apply(_ theme: AppTheme) {
        guard self.theme(id: theme.id) != nil else { return }
        activeThemeID = theme.id
        persist()
    }

    /// Adds or updates a custom theme and makes it active. When editing, the
    /// previous photo background file is removed after the new one is saved.
    func saveCustomTheme(_ theme: AppTheme, replacing previous: AppTheme?) {
        var cleaned = theme.normalized()
        // Editing keeps the original id; a new theme always gets its own id.
        if let previous {
            cleaned.id = previous.id
        } else if customThemes.contains(where: { $0.id == cleaned.id }) {
            cleaned.id = UUID().uuidString
        }

        if let index = customThemes.firstIndex(where: { $0.id == cleaned.id }) {
            customThemes[index] = cleaned
        } else {
            customThemes.append(cleaned)
        }
        activeThemeID = cleaned.id

        if let previous,
           let oldFile = previous.background?.photoFileName,
           oldFile != cleaned.background?.photoFileName {
            BackgroundFiles.remove(oldFile)
        }
        persist()
    }

    func deleteCustomTheme(_ theme: AppTheme) {
        guard !theme.isBuiltIn else { return }
        customThemes.removeAll { $0.id == theme.id }
        if activeThemeID == theme.id {
            activeThemeID = BuiltInThemes.defaultTheme.id
        }
        if let file = theme.background?.photoFileName {
            BackgroundFiles.remove(file)
        }
        persist()
    }

    /// Additive import: never overwrites an existing custom theme.
    func restoreCustomTheme(_ theme: AppTheme) {
        guard !theme.isBuiltIn, !customThemes.contains(where: { $0.id == theme.id }) else { return }
        customThemes.append(theme.normalized())
        persist()
    }

    /// Restoring an export onto a fresh phone should also restore its active
    /// theme; an existing choice on this phone is left untouched.
    func adoptRestoredActiveThemeIfDefault(_ id: String) {
        guard activeThemeID == BuiltInThemes.defaultTheme.id, self.theme(id: id) != nil else { return }
        activeThemeID = id
        persist()
    }

    func nextCustomThemeID() -> String {
        UUID().uuidString
    }

    // MARK: - Persistence

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            return
        }
        customThemes = stored.custom.map { $0.normalized() }
        if self.theme(id: stored.activeID) != nil {
            activeThemeID = stored.activeID
        } else {
            activeThemeID = BuiltInThemes.defaultTheme.id
        }
    }

    private func persist() {
        let stored = Stored(custom: customThemes, activeID: activeThemeID)
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
