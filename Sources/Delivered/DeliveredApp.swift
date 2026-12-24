import SwiftData
import SwiftUI

@main
struct DeliveredApp: App {
    var body: some Scene {
        WindowGroup {
            ContactsListView()
                .tint(Palette.bubble)
        }
        .modelContainer(for: [Contact.self, Message.self])
    }
}
