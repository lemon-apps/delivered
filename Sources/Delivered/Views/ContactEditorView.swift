import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Create a person (contact == nil) or edit one: a name and an optional
/// avatar — a photo, or an emoji on a coloured background.
struct ContactEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let contact: Contact?
    var onCreated: ((Contact) -> Void)?

    @State private var name: String
    @State private var photoData: Data?
    @State private var avatarEmoji: String?
    @State private var avatarColorID: String?
    @State private var showingAvatarEditor = false
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    init(contact: Contact?, onCreated: ((Contact) -> Void)? = nil) {
        self.contact = contact
        self.onCreated = onCreated
        _name = State(initialValue: contact?.name ?? "")
        _photoData = State(initialValue: contact?.photoData)
        _avatarEmoji = State(initialValue: contact?.avatarEmoji)
        _avatarColorID = State(initialValue: contact?.avatarColorID)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 12) {
                        Button {
                            showingAvatarEditor = true
                        } label: {
                            AvatarCircle(
                                name: trimmedName.isEmpty ? "Someone" : trimmedName,
                                photoData: photoData,
                                emoji: avatarEmoji,
                                colorID: avatarColorID,
                                size: 104
                            )
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "pencil")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                                    .background(Palette.bubble, in: Circle())
                                    .overlay {
                                        Circle().strokeBorder(.white.opacity(0.5), lineWidth: 1)
                                    }
                                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                                    .offset(x: 2, y: 2)
                            }
                            .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(avatarAccessibilityLabel)
                        .accessibilityHint("Opens photo, emoji, and initials options")

                        Button {
                            showingAvatarEditor = true
                        } label: {
                            Label(avatarButtonTitle, systemImage: "person.crop.circle")
                        }
                        .buttonStyle(.glass)

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                } footer: {
                    Text("Use a photo, or pick an emoji with a background color. Without either, initials are shown.")
                }

                Section("Name") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                }

                if let contact {
                    Section {
                        Button("Delete \(contact.name)", role: .destructive) {
                            isConfirmingDelete = true
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(DeliveredBackground())
            .navigationTitle(contact == nil ? "New Person" : "Edit Person")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(contact == nil ? "Create" : "Save") { save() }
                        .disabled(trimmedName.isEmpty)
                }
            }
            .sheet(isPresented: $showingAvatarEditor) {
                AvatarEditorView(
                    name: trimmedName.isEmpty ? "Someone" : trimmedName,
                    photoData: $photoData,
                    emoji: $avatarEmoji,
                    colorID: $avatarColorID
                )
            }
            .alert(
                "Delete “\(contact?.name ?? "")”?",
                isPresented: $isConfirmingDelete
            ) {
                Button("Delete", role: .destructive) { deleteContact() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This deletes your whole conversation with \(contact?.name ?? "this person"), including every voice memo and message in it. This can’t be undone.")
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasAvatar: Bool {
        (avatarEmoji?.isEmpty == false) || photoData != nil
    }

    private var avatarButtonTitle: String {
        hasAvatar ? "Edit Avatar" : "Add Photo or Emoji"
    }

    private var avatarAccessibilityLabel: String {
        if let avatarEmoji, !avatarEmoji.isEmpty {
            let colorName = AvatarPalette.option(for: avatarColorID).name.lowercased()
            return "Emoji avatar \(avatarEmoji) on \(colorName) background"
        }
        if photoData != nil {
            return "Photo avatar"
        }
        return "Initials avatar"
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }
        let finalEmoji = avatarEmoji.flatMap { value -> String? in
            let cleaned = AvatarPalette.sanitizedEmoji(value)
            return cleaned.isEmpty ? nil : cleaned
        }
        let finalColorID = finalEmoji == nil ? nil : AvatarPalette.option(for: avatarColorID).id
        let finalPhoto = finalEmoji == nil ? photoData : nil

        if let contact {
            contact.name = trimmedName
            contact.photoData = finalPhoto
            contact.avatarEmoji = finalEmoji
            contact.avatarColorID = finalColorID
            do {
                try context.save()
            } catch {
                errorMessage = "Couldn’t save: \(error.localizedDescription)"
                return
            }
            dismiss()
        } else {
            let created = Contact(
                name: trimmedName,
                photoData: finalPhoto,
                avatarEmoji: finalEmoji,
                avatarColorID: finalColorID
            )
            context.insert(created)
            do {
                try context.save()
            } catch {
                context.delete(created)
                errorMessage = "Couldn’t save: \(error.localizedDescription)"
                return
            }
            dismiss()
            onCreated?(created)
        }
    }

    private func deleteContact() {
        guard let contact else { return }
        Library.delete(contact: contact, in: context)
        dismiss()
    }
}
