import Foundation
import SwiftData

enum BackupError: LocalizedError {
    case notAnExport
    case unsupportedVersion(Int)
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .notAnExport:
            return "That file isn’t a Delivered export. Choose the .zip file that Export Everything saved."
        case .unsupportedVersion(let version):
            return "That export is from a newer version of Delivered (format \(version)). Update the app and try again."
        case .saveFailed(let reason):
            return "The export was read, but your library could not be saved: \(reason)"
        }
    }
}

struct ImportSummary {
    var contactsAdded = 0
    var messagesAdded = 0
    var themesAdded = 0
    var alreadyPresent = 0
    var skippedMissingAudio = 0
    var skippedMissingImages = 0
    var skippedInvalid = 0

    var title: String {
        contactsAdded == 0 && messagesAdded == 0 && themesAdded == 0 ? "Nothing New" : "Restore Complete"
    }

    var message: String {
        var parts: [String] = []
        if themesAdded > 0 {
            parts.append("\(themesAdded) \(themesAdded == 1 ? "theme" : "themes")")
        }
        if contactsAdded > 0 {
            parts.append("\(contactsAdded) \(contactsAdded == 1 ? "person" : "people")")
        }
        if messagesAdded > 0 {
            parts.append("\(messagesAdded) \(messagesAdded == 1 ? "memo or message" : "memos and messages")")
        }

        var text: String
        if parts.isEmpty {
            text = "Everything in this export is already on this phone. Nothing was changed."
        } else {
            text = "Restored " + parts.joined(separator: " and ") + "."
        }
        if alreadyPresent > 0 {
            text += "\n\(alreadyPresent) \(alreadyPresent == 1 ? "entry was" : "entries were") already here and left untouched."
        }
        if skippedMissingAudio > 0 {
            text += "\n\(skippedMissingAudio) voice \(skippedMissingAudio == 1 ? "memo was" : "memos were") skipped because the audio file was missing from the export."
        }
        if skippedMissingImages > 0 {
            text += "\n\(skippedMissingImages) \(skippedMissingImages == 1 ? "photo was" : "photos were") skipped because the image file was missing from the export."
        }
        if skippedInvalid > 0 {
            text += "\n\(skippedInvalid) \(skippedInvalid == 1 ? "entry was" : "entries were") skipped because \(skippedInvalid == 1 ? "it was" : "they were") incomplete or unreadable."
        }
        return text
    }
}

/// Export and restore. The export is a plain zip folder:
///
///     export.json   everything, machine-readable
///     index.md      the same thing in readable Markdown
///     audio/        every voice memo (.m4a)
///     photos/       contact photos, if any
///     backgrounds/  background photos (themes and older per-thread data)
///     previews/     link preview images
///
/// Restoring is additive: it never deletes or overwrites what is already on
/// the phone, matches by ID so importing twice changes nothing, and reports
/// anything it had to skip.
@MainActor
enum BackupService {
    static let formatName = "delivered-export"
    /// v2 adds photos and GIFs (`image` in export.json, files under `images/`).
    /// v3 adds per-thread backgrounds (`background`, plus `backgrounds/` files
    /// for custom photos). v4 simplifies the color background to hue, gradient
    /// and tone. v5 adds app themes (`themes` and `activeThemeID`, with theme
    /// background photos under `backgrounds/`) and link previews (`linkPreview`
    /// and `previews/`). Older v1–v4 exports still restore.
    static let formatVersion = 5
    static let oldestReadableVersion = 1

    // MARK: - Export

    static func export(from context: ModelContext) throws -> URL {
        let contacts = try context.fetch(FetchDescriptor<Contact>(sortBy: [SortDescriptor(\.createdAt)]))
        let exportedAt = Date()

        var manifestContacts: [BackupContact] = []
        var photoEntries: [ZipArchive.Entry] = []
        var audioEntries: [ZipArchive.Entry] = []
        var imageEntries: [ZipArchive.Entry] = []
        var backgroundEntries: [ZipArchive.Entry] = []
        var previewEntries: [ZipArchive.Entry] = []
        var backgroundFileNames = Set<String>()

        for contact in contacts {
            var photoPath: String?
            if let data = contact.photoData, !data.isEmpty {
                let path = "photos/\(contact.id.uuidString).\(photoExtension(for: data))"
                photoPath = path
                photoEntries.append(.init(name: path, data: data))
            }

            var backgroundPhotoPath: String?
            if let background = contact.background, background.kind == .photo,
               let fileName = background.photoFileName,
               let data = BackgroundFiles.data(for: fileName) {
                let path = "backgrounds/\(fileName)"
                backgroundPhotoPath = path
                if backgroundFileNames.insert(fileName).inserted {
                    backgroundEntries.append(.init(name: path, data: data))
                }
            }

            let ordered = (contact.messages ?? []).sorted(by: isOrderedBefore)
            var exportedMessages: [BackupMessage] = []
            for message in ordered {
                var audioPath: String?
                if let fileName = message.audioFileName {
                    let url = AudioFiles.url(for: fileName)
                    if let data = try? Data(contentsOf: url) {
                        let path = "audio/\(fileName)"
                        audioPath = path
                        audioEntries.append(.init(name: path, data: data))
                    }
                }
                var imagePath: String?
                if let fileName = message.imageFileName {
                    let url = ImageFiles.url(for: fileName)
                    if let data = try? Data(contentsOf: url) {
                        let path = "images/\(fileName)"
                        imagePath = path
                        imageEntries.append(.init(name: path, data: data))
                    }
                }
                var exportedPreview = message.linkPreview
                var previewImagePath: String?
                if let preview = exportedPreview, let fileName = preview.imageFileName {
                    if let data = LinkPreviewFiles.data(for: fileName) {
                        let path = "previews/\(fileName)"
                        previewImagePath = path
                        previewEntries.append(.init(name: path, data: data))
                    } else {
                        exportedPreview?.imageFileName = nil
                    }
                }
                exportedMessages.append(BackupMessage(
                    id: message.id.uuidString,
                    createdAt: isoString(from: message.createdAt),
                    text: message.text,
                    transcript: message.transcript,
                    audio: audioPath,
                    duration: message.duration,
                    wasInterrupted: message.wasInterrupted,
                    image: imagePath,
                    linkPreview: exportedPreview,
                    linkPreviewImage: previewImagePath
                ))
            }

            manifestContacts.append(BackupContact(
                id: contact.id.uuidString,
                name: contact.name,
                isPinned: contact.isPinned,
                createdAt: isoString(from: contact.createdAt),
                photo: photoPath,
                emoji: contact.avatarEmoji,
                emojiColor: contact.avatarEmoji == nil ? nil : contact.avatarColorID,
                background: contact.background,
                backgroundPhoto: backgroundPhotoPath,
                messages: exportedMessages
            ))
        }

        let themeStore = ThemeStore.shared
        let exportedThemes = themeStore.customThemes
        for theme in exportedThemes {
            guard let background = theme.background, background.kind == .photo,
                  let fileName = background.photoFileName,
                  let data = BackgroundFiles.data(for: fileName) else { continue }
            if backgroundFileNames.insert(fileName).inserted {
                backgroundEntries.append(.init(name: "backgrounds/\(fileName)", data: data))
            }
        }

        let manifest = BackupFile(
            format: formatName,
            version: formatVersion,
            exportedAt: isoString(from: exportedAt),
            contacts: manifestContacts,
            themes: exportedThemes.isEmpty ? nil : exportedThemes,
            activeThemeID: themeStore.activeThemeID
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let json = try encoder.encode(manifest)

        var entries: [ZipArchive.Entry] = [
            .init(name: "export.json", data: json),
            .init(name: "index.md", data: Data(MarkdownIndex.render(manifest).utf8)),
        ]
        entries.append(contentsOf: photoEntries)
        entries.append(contentsOf: audioEntries)
        entries.append(contentsOf: imageEntries)
        entries.append(contentsOf: previewEntries)
        entries.append(contentsOf: backgroundEntries)

        let archive = ZipArchive.makeArchive(entries: entries)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Exports", isDirectory: true)
        try? FileManager.default.removeItem(at: directory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let stamp = exportStamp(from: exportedAt)
        let url = directory.appendingPathComponent("Delivered-Export-\(stamp).zip")
        try archive.write(to: url, options: .atomic)
        return url
    }

    // MARK: - Import

    static func importArchive(from url: URL, into context: ModelContext) throws -> ImportSummary {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }

        let archiveData = try Data(contentsOf: url, options: .mappedIfSafe)
        let entries = try ZipArchive.read(archiveData)

        guard let manifestData = entries["export.json"] else {
            throw BackupError.notAnExport
        }
        guard let manifest = try? JSONDecoder().decode(BackupFile.self, from: manifestData),
              manifest.format == formatName else {
            throw BackupError.notAnExport
        }
        guard manifest.version >= oldestReadableVersion else {
            throw BackupError.unsupportedVersion(manifest.version)
        }
        guard manifest.version <= formatVersion else {
            throw BackupError.unsupportedVersion(manifest.version)
        }

        let existingContacts = try context.fetch(FetchDescriptor<Contact>())
        var contactsByID: [UUID: Contact] = [:]
        for contact in existingContacts { contactsByID[contact.id] = contact }

        let existingMessages = try context.fetch(FetchDescriptor<Message>())
        var messageIDs = Set(existingMessages.map(\.id))

        var summary = ImportSummary()
        try AudioFiles.prepareDirectory()
        try ImageFiles.prepareDirectory()
        try BackgroundFiles.prepareDirectory()
        try LinkPreviewFiles.prepareDirectory()

        restoreThemes(from: manifest, entries: entries, summary: &summary)

        for exportedContact in manifest.contacts {
            guard let contactID = UUID(uuidString: exportedContact.id),
                  !exportedContact.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                summary.skippedInvalid += 1
                continue
            }

            let contact: Contact
            if let existing = contactsByID[contactID] {
                contact = existing
            } else {
                let cleanedEmoji = AvatarPalette.sanitizedEmoji(exportedContact.emoji ?? "")
                let restoredEmoji = cleanedEmoji.isEmpty ? nil : cleanedEmoji
                let restoredColor = restoredEmoji == nil
                    ? nil
                    : AvatarPalette.option(for: exportedContact.emojiColor).id
                let created = Contact(
                    name: exportedContact.name,
                    photoData: nil,
                    avatarEmoji: restoredEmoji,
                    avatarColorID: restoredColor,
                    isPinned: exportedContact.isPinned,
                    createdAt: isoDate(from: exportedContact.createdAt) ?? Date()
                )
                created.id = contactID
                if restoredEmoji == nil,
                   let photoPath = exportedContact.photo,
                   let photo = entries[photoPath] {
                    created.photoData = photo
                }
                if let restoredBackground = restoreBackground(
                    exportedContact,
                    entries: entries
                ) {
                    created.background = restoredBackground
                }
                context.insert(created)
                contactsByID[contactID] = created
                summary.contactsAdded += 1
                contact = created
            }

            for exportedMessage in exportedContact.messages {
                guard let messageID = UUID(uuidString: exportedMessage.id) else {
                    summary.skippedInvalid += 1
                    continue
                }
                if messageIDs.contains(messageID) {
                    summary.alreadyPresent += 1
                    continue
                }

                var audioFileName: String?
                if let audioPath = exportedMessage.audio {
                    guard let audio = entries[audioPath] else {
                        summary.skippedMissingAudio += 1
                        continue
                    }
                    let candidate = URL(fileURLWithPath: audioPath).lastPathComponent
                    let fileName = isSafeFileName(candidate) ? candidate : AudioFiles.newFileName()
                    let destination = AudioFiles.url(for: fileName)
                    do {
                        try audio.write(to: destination, options: .atomic)
                    } catch {
                        summary.skippedInvalid += 1
                        continue
                    }
                    AudioFiles.protect(destination)
                    audioFileName = fileName
                }

                var imageFileName: String?
                var imageWidth = 0
                var imageHeight = 0
                if let imagePath = exportedMessage.image {
                    guard let imageData = entries[imagePath],
                          ImageFiles.dimensions(for: imageData) != nil else {
                        summary.skippedMissingImages += 1
                        continue
                    }
                    let candidate = URL(fileURLWithPath: imagePath).lastPathComponent
                    let ext = ImageFiles.fileExtension(for: candidate)
                    let supported = ["gif", "jpg", "jpeg", "png"].contains(ext)
                    let fileName = (isSafeFileName(candidate) && supported)
                        ? candidate
                        : ImageFiles.newFileName(extension: supported ? ext : (ImageFiles.isGIFData(imageData) ? "gif" : "jpg"))
                    let destination = ImageFiles.url(for: fileName)
                    do {
                        try imageData.write(to: destination, options: .atomic)
                    } catch {
                        summary.skippedInvalid += 1
                        continue
                    }
                    ImageFiles.protect(destination)
                    imageFileName = fileName
                    if let size = ImageFiles.dimensions(for: imageData) {
                        imageWidth = size.width
                        imageHeight = size.height
                    }
                }

                let hasText = !(exportedMessage.text ?? "").isEmpty
                guard audioFileName != nil || imageFileName != nil || hasText else {
                    summary.skippedInvalid += 1
                    continue
                }

                var restoredPreview: LinkPreview?
                if var preview = exportedMessage.linkPreview,
                   let previewURL = URL(string: preview.url),
                   LinkPreviewExtractor.isSafeRemoteURL(previewURL) {
                    preview.imageFileName = nil
                    if let imagePath = exportedMessage.linkPreviewImage,
                       let previewData = entries[imagePath],
                       ImageFiles.dimensions(for: previewData) != nil {
                        let candidate = URL(fileURLWithPath: imagePath).lastPathComponent
                        let ext = ImageFiles.fileExtension(for: candidate)
                        let supported = ["jpg", "jpeg", "png"].contains(ext)
                        let fileName = (isSafeFileName(candidate) && supported)
                            ? candidate
                            : LinkPreviewFiles.newFileName()
                        let destination = LinkPreviewFiles.url(for: fileName)
                        if (try? previewData.write(to: destination, options: .atomic)) != nil {
                            LinkPreviewFiles.protect(destination)
                            preview.imageFileName = fileName
                        }
                    }
                    restoredPreview = preview
                }

                let message = Message(
                    audioFileName: audioFileName,
                    duration: exportedMessage.duration,
                    text: exportedMessage.text,
                    transcript: exportedMessage.transcript,
                    wasInterrupted: exportedMessage.wasInterrupted,
                    imageFileName: imageFileName,
                    imageWidth: imageWidth,
                    imageHeight: imageHeight,
                    createdAt: isoDate(from: exportedMessage.createdAt) ?? Date(),
                    contact: contact
                )
                message.id = messageID
                message.linkPreview = restoredPreview
                context.insert(message)
                messageIDs.insert(messageID)
                summary.messagesAdded += 1
            }
        }

        if context.hasChanges {
            do {
                try context.save()
            } catch {
                context.rollback()
                throw BackupError.saveFailed(error.localizedDescription)
            }
        }
        return summary
    }

    // MARK: - Helpers

    /// Validates an exported background, writing its photo into Backgrounds/
    /// when present. A photo background with a missing/unreadable file falls
    /// back to the standard backdrop rather than showing an empty screen.
    private static func restoreBackground(
        _ exported: BackupContact,
        entries: [String: Data]
    ) -> ThreadBackground? {
        guard var background = exported.background else { return nil }
        guard background.kind == .photo else {
            background.photoFileName = nil
            return background
        }
        guard let photoPath = exported.backgroundPhoto,
              let data = entries[photoPath],
              ImageFiles.dimensions(for: data) != nil else {
            return nil
        }
        let candidate = URL(fileURLWithPath: photoPath).lastPathComponent
        let ext = ImageFiles.fileExtension(for: candidate)
        let supported = ["jpg", "jpeg", "png"].contains(ext)
        let fileName = (isSafeFileName(candidate) && supported)
            ? candidate
            : BackgroundFiles.newFileName()
        let destination = BackgroundFiles.url(for: fileName)
        do {
            try data.write(to: destination, options: .atomic)
        } catch {
            return nil
        }
        BackgroundFiles.protect(destination)
        background.photoFileName = fileName
        return background
    }

    /// Restores custom themes additively: existing themes are left untouched,
    /// missing photo backgrounds are copied into Backgrounds/ first, and an
    /// exported active theme is adopted only when this phone is still on Glass.
    private static func restoreThemes(
        from manifest: BackupFile,
        entries: [String: Data],
        summary: inout ImportSummary
    ) {
        let store = ThemeStore.shared
        for exported in manifest.themes ?? [] {
            guard !exported.isBuiltIn, !exported.id.isEmpty else { continue }
            if store.theme(id: exported.id) != nil { continue }

            var theme = exported
            if var background = theme.background, background.kind == .photo {
                if let fileName = background.photoFileName,
                   let data = entries["backgrounds/\(fileName)"],
                   ImageFiles.dimensions(for: data) != nil {
                    let destination = BackgroundFiles.url(for: fileName)
                    if BackgroundFiles.isSafeFileName(fileName), !BackgroundFiles.exists(fileName) {
                        do {
                            try data.write(to: destination, options: .atomic)
                            BackgroundFiles.protect(destination)
                        } catch {
                            background = .photo(fileName: nil, dim: background.photoDim, blur: background.photoBlur)
                        }
                    } else if !BackgroundFiles.isSafeFileName(fileName) {
                        let newName = BackgroundFiles.newFileName()
                        let newDestination = BackgroundFiles.url(for: newName)
                        if let _ = try? data.write(to: newDestination, options: .atomic) {
                            BackgroundFiles.protect(newDestination)
                            background.photoFileName = newName
                        } else {
                            background = .photo(fileName: nil, dim: background.photoDim, blur: background.photoBlur)
                        }
                    }
                    theme.background = background
                } else {
                    // Missing or unreadable image: keep the theme, drop to default backdrop.
                    theme.background = nil
                }
            }
            store.restoreCustomTheme(theme)
            summary.themesAdded += 1
        }

        if let active = manifest.activeThemeID {
            store.adoptRestoredActiveThemeIfDefault(active)
        }
    }

    private static func isOrderedBefore(_ a: Message, _ b: Message) -> Bool {
        if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
        return a.id.uuidString < b.id.uuidString
    }

    private static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/") && !name.contains("\\") && !name.contains("..")
    }

    private static func photoExtension(for data: Data) -> String {
        if data.starts(with: [0xFF, 0xD8, 0xFF]) { return "jpg" }
        if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return "png" }
        return "img"
    }

    private static func exportStamp(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmm"
        return formatter.string(from: date)
    }
}
