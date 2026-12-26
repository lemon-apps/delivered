import SwiftData
import SwiftUI

@main
struct DeliveredApp: App {
    @State private var customThemeStore = CustomThemeStore.shared

    var body: some Scene {
        WindowGroup {
            ContactsListView()
                .tint(Palette.bubble)
                .environment(customThemeStore)
        }
        .modelContainer(for: [Contact.self, Message.self])
    }
}
