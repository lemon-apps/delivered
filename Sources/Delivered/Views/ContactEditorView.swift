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
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 12) {
                        AvatarCircle(
                            name: trimmedName.isEmpty ? "Someone" : trimmedName,
                            photoData: photoData,
                            emoji: avatarEmoji,
                            colorID: avatarColorID,
                            size: 104
                        )
                        .shadow(color: .black.opacity(0.14), radius: 10, y: 4)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(avatarAccessibilityLabel)

                        Button {
                            showingAvatarEditor = true
                        } label: {
                            Label(avatarButtonTitle, systemImage: "person.crop.circle")
                        }
                        .buttonStyle(.glass)
                        .accessibilityHint("Opens photo and emoji options")

                        Text("Use a photo, or pick an emoji with a background color. Without either, initials are shown.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Name")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 14)

                        TextField("Name", text: $name)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 48)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                            .padding(.horizontal, 16)
                    }

                    if let contact {
                        Button(role: .destructive) {
                            isConfirmingDelete = true
                        } label: {
                            Text("Delete \(contact.name)")
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .frame(minHeight: 52)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.red)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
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
