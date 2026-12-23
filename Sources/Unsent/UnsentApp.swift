import SwiftData
import SwiftUI

@main
struct UnsentApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Contact.self, Message.self])
    }
}
