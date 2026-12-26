import SwiftData
import SwiftUI

@main
struct DeliveredApp: App {
    @State private var themeStore = ThemeStore.shared

    var body: some Scene {
        WindowGroup {
            ThemeRootView()
                .environment(themeStore)
        }
        .modelContainer(for: [Contact.self, Message.self])
    }
}

/// Applies the active theme to the whole app: font, bubble/accent colour and
/// background all follow the one selected theme.
private struct ThemeRootView: View {
    @Environment(ThemeStore.self) private var themeStore

    var body: some View {
        let theme = themeStore.activeTheme
        ContactsListView()
            .tint(theme.bubbleChoice.base)
            .environment(\.appTheme, theme)
            .environment(\.font, theme.fontChoice.font(.body))
    }
}
