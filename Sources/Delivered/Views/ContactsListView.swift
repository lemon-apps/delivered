import SwiftData
import SwiftUI

/// The home screen: everyone you talk to, like the Messages conversation list.
/// Pull down to search across every thread by words or date.
struct ContactsListView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var systemColorScheme
    @Query private var contacts: [Contact]
    @StateObject private var reminderRouter = ReminderRouter.shared

    @State private var path: [ThreadRoute] = []
    @State private var editorRoute: EditorRoute?
    @State private var contactPendingDelete: Contact?
    @State private var showingSettings = false
    @State private var searchQuery = ""

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if !trimmedQuery.isEmpty {
                    searchResults
                } else if contacts.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .background {
                DeliveredBackground()
                    .ignoresSafeArea()
            }
            .overlay(alignment: .bottomTrailing) {
                if !contacts.isEmpty, trimmedQuery.isEmpty {
                    Button {
                        editorRoute = EditorRoute(contact: nil)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 56, height: 56)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .circle)
                    .padding(.trailing, 20)
                    .padding(.bottom, 20)
                    .accessibilityLabel("New Person")
                }
            }
            .task {
                RecordingRecovery.recoverIfNeeded(in: context)
                await ReminderScheduler.rescheduleUpcoming(in: context)
                consumePendingReminderIfNeeded()
            }
            .onChange(of: reminderRouter.route) { _, route in
                if route != nil { consumePendingReminderIfNeeded() }
            }
            .navigationTitle("Delivered")
            .searchable(
                text: $searchQuery,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search"
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                            .foregroundStyle(.primary)
                    }
                    .tint(.primary)
                    .foregroundStyle(.primary)
                    .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(for: ThreadRoute.self) { route in
                if let contact = contacts.first(where: { $0.id == route.contactID }) {
                    ThreadView(contact: contact, focusMessageID: route.messageID)
                }
            }
            .sheet(item: $editorRoute) { route in
                ContactEditorView(contact: route.contact, systemColorScheme: systemColorScheme) { created in
                    path.append(ThreadRoute(contactID: created.id, messageID: nil))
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

    // MARK: - Search

    private var trimmedQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var searchResults: some View {
        let results = SearchIndex.results(in: contacts, query: trimmedQuery)
        return Group {
            if results.isEmpty {
                VStack(spacing: 8) {
                    Text("No matches.")
                        .themeFont(.body, weight: .medium)
                        .foregroundStyle(.secondary)
                    Text("Try a word or a date, like “December 23”.")
                        .themeFont(.subheadline)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 32)
                .multilineTextAlignment(.center)
            } else {
                List {
                    ForEach(results) { result in
                        NavigationLink(value: ThreadRoute(
                            contactID: result.contact.id,
                            messageID: result.message.id
                        )) {
                            SearchResultRow(result: result)
                        }
                        .listRowBackground(Color.clear)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        Button {
            editorRoute = EditorRoute(contact: nil)
        } label: {
            VStack(spacing: 14) {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.system(size: 42, weight: .regular))
                    .foregroundStyle(Palette.bubble)
                    .symbolRenderingMode(.hierarchical)

                Text("Who do you want to talk to?")
                    .themeFont(.title3, weight: .semibold)
                    .foregroundStyle(.primary)

                Text("Add someone by name or photo. Nothing leaves this iPhone.")
                    .themeFont(.footnote)
                    .foregroundStyle(.secondary)

                Label("New Person", systemImage: "plus")
                    .themeFont(.subheadline, weight: .semibold)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .glassEffect(
                        .regular.tint(Palette.bubble.opacity(0.22)),
                        in: .capsule
                    )
                    .padding(.top, 4)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Who do you want to talk to?")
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
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .bottom) {
            Color.clear.frame(height: 72)
        }
    }

    private func row(for contact: Contact) -> some View {
        NavigationLink(value: ThreadRoute(contactID: contact.id, messageID: nil)) {
            ContactRow(contact: contact)
        }
        .listRowBackground(Color.clear)
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                contactPendingDelete = contact
            } label: {
                Label("Delete", systemImage: "trash")
            }
            .tint(.red)

            Button {
                togglePin(contact)
            } label: {
                Label(
                    contact.isPinned ? "Unpin" : "Pin",
                    systemImage: contact.isPinned ? "pin.slash" : "pin"
                )
            }
            .tint(Palette.pin)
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

    /// A reminder notification was tapped: open that thread and focus its message.
    private func consumePendingReminderIfNeeded() {
        guard let route = reminderRouter.route else { return }
        guard let contact = contacts.first(where: { $0.id == route.contactID }),
              (contact.messages ?? []).contains(where: { $0.id == route.messageID }) else {
            reminderRouter.route = nil
            return
        }
        reminderRouter.route = nil
        showingSettings = false
        editorRoute = nil
        searchQuery = ""
        path = [ThreadRoute(contactID: route.contactID, messageID: route.messageID)]
    }
}

/// Everything a pushed thread needs to know: whose conversation,
/// and optionally which memo to land on (from a search result).
private struct ThreadRoute: Hashable {
    let contactID: UUID
    let messageID: UUID?
}

private struct EditorRoute: Identifiable {
    let id = UUID()
    let contact: Contact?
}
