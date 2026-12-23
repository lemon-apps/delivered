import SwiftData
import SwiftUI

@main
struct DeliveredApp: App {
    var body: some Scene {
        WindowGroup {
            ContactsListView()
        }
        .modelContainer(for: [Contact.self, Message.self])
    }
}
