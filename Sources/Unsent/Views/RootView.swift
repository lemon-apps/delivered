import SwiftData
import SwiftUI

/// For now the app opens straight into the one thread.
/// Milestone 5 replaces this with the conversation list.
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Contact.createdAt) private var contacts: [Contact]
    @State private var didCreateDefault = false

    var body: some View {
        Group {
            if let contact = contacts.first {
                ThreadView(contact: contact)
            } else {
                Color(.systemBackground)
                    .ignoresSafeArea()
            }
        }
        .task {
            guard contacts.isEmpty, !didCreateDefault else { return }
            didCreateDefault = true
            context.insert(Contact(name: "Someone"))
            try? context.save()
        }
    }
}
