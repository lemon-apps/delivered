import SwiftData
import SwiftUI

@main
struct UnsentApp: App {
    var body: some Scene {
        WindowGroup {
            ContactsListView()
        }
        .modelContainer(for: [Contact.self, Message.self])
    }
}
