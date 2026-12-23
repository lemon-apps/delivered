import SwiftData
import SwiftUI

/// The home screen: everyone you talk to, like the Messages conversation list.
struct ContactsListView: View {
    @Environment(\.modelContext) private var context
    @Query private var contacts: [Contact]

    @State private var path: [Contact] = []
    @State private var editorRoute: EditorRoute?
    @State private var contactPendingDelete: Contact?
    @State private var showingSettings = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if contacts.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("Unsent")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        editorRoute = EditorRoute(contact: nil)
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("New Person")

                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: Contact.self) { contact in
                ThreadView(contact: contact)
            }
            .sheet(item: $editorRoute) { route in
                ContactEditorView(contact: route.contact) { created in
                    path.append(created)
                }
            }
            .alert(
                "Delete “\(contactPendingDelete?.name ?? "")”?",
                isPresented: deleteIsPresented,
                presenting: contactPendingDelete
            ) { contact in
                Button("Delete", role: .destructive) {
                    Library.delete(contact: contact, in: context)
                }
                Button("Cancel", role: .cancel) {}
            } message: { contact in
                Text("This deletes your whole conversation with \(contact.name), including every voice memo and message in it. This can’t be undone.")
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        Button {
            editorRoute = EditorRoute(contact: nil)
        } label: {
            Text("Who do you want to talk to?")
                .font(.title3.weight(.medium))
                .foregroundStyle(Palette.bubble)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Creates a new person")
    }

    // MARK: - List

    /// Pinned people first, then most recently used.
    private var sortedContacts: [Contact] {
        contacts.sorted { a, b in
            if a.isPinned != b.isPinned { return a.isPinned }
            let aDate = a.lastActivityAt
            let bDate = b.lastActivityAt
            if aDate != bDate { return aDate > bDate }
            return a.createdAt > b.createdAt
        }
    }

    private var list: some View {
        let pinned = sortedContacts.filter(\.isPinned)
        let others = sortedContacts.filter { !$0.isPinned }
        return List {
            if !pinned.isEmpty {
                Section("Pinned") {
                    ForEach(pinned) { contact in
                        row(for: contact)
                    }
                }
            }
            if !others.isEmpty {
                Section {
                    ForEach(others) { contact in
                        row(for: contact)
                    }
                }
            }
        }
        .listStyle(.plain)
    }

    private func row(for contact: Contact) -> some View {
        NavigationLink {
            ThreadView(contact: contact)
        } label: {
            ContactRow(contact: contact)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                contactPendingDelete = contact
            } label: {
                Label("Delete", systemImage: "trash")
            }
            Button {
                togglePin(contact)
            } label: {
                Label(
                    contact.isPinned ? "Unpin" : "Pin",
                    systemImage: contact.isPinned ? "pin.slash" : "pin"
                )
            }
            .tint(Palette.bubble)
        }
        .contextMenu {
            Button {
                editorRoute = EditorRoute(contact: contact)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
            Button {
                togglePin(contact)
            } label: {
                Label(
                    contact.isPinned ? "Unpin" : "Pin",
                    systemImage: contact.isPinned ? "pin.slash" : "pin"
                )
            }
            Button(role: .destructive) {
                contactPendingDelete = contact
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var deleteIsPresented: Binding<Bool> {
        Binding(
            get: { contactPendingDelete != nil },
            set: { if !$0 { contactPendingDelete = nil } }
        )
    }

    private func togglePin(_ contact: Contact) {
        contact.isPinned.toggle()
        try? context.save()
    }
}

private struct EditorRoute: Identifiable {
    let id = UUID()
    let contact: Contact?
}
