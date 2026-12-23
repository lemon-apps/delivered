import PhotosUI
import SwiftData
import SwiftUI
import UIKit

/// Create a person (contact == nil) or edit one: just a name and an optional photo.
struct ContactEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let contact: Contact?
    var onCreated: ((Contact) -> Void)?

    @State private var name: String
    @State private var photoData: Data?
    @State private var photoItem: PhotosPickerItem?
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    init(contact: Contact?, onCreated: ((Contact) -> Void)? = nil) {
        self.contact = contact
        self.onCreated = onCreated
        _name = State(initialValue: contact?.name ?? "")
        _photoData = State(initialValue: contact?.photoData)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 12) {
                        avatarPreview

                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Text(photoData == nil ? "Add Photo" : "Change Photo")
                        }

                        if photoData != nil {
                            Button("Remove Photo", role: .destructive) {
                                photoData = nil
                            }
                            .font(.subheadline)
                        }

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
                    Text("Photo is optional. Without one, their initials are shown.")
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
            .onChange(of: photoItem) { _, newItem in
                loadPhoto(newItem)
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

    private var previewInitials: String {
        let letters = trimmedName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    @ViewBuilder
    private var avatarPreview: some View {
        if let photoData, let image = UIImage(data: photoData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 96, height: 96)
                .clipShape(Circle())
                .accessibilityLabel("Photo preview")
        } else {
            Circle()
                .fill(Color.secondary.opacity(0.18))
                .frame(width: 96, height: 96)
                .overlay {
                    Text(previewInitials)
                        .font(.title.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .accessibilityHidden(true)
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            do {
                if let data = try await item.loadTransferable(type: Data.self),
                   let processed = ContactPhoto.process(data) {
                    photoData = processed
                    errorMessage = nil
                } else {
                    errorMessage = "That photo couldn’t be loaded. Try another one."
                }
            } catch {
                errorMessage = "That photo couldn’t be loaded. Try another one."
            }
        }
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }

        if let contact {
            contact.name = trimmedName
            contact.photoData = photoData
            do {
                try context.save()
            } catch {
                errorMessage = "Couldn’t save: \(error.localizedDescription)"
                return
            }
            dismiss()
        } else {
            let created = Contact(name: trimmedName, photoData: photoData)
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
