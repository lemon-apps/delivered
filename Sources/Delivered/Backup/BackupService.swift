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
    var alreadyPresent = 0
    var skippedMissingAudio = 0
    var skippedMissingImages = 0
    var skippedInvalid = 0

    var title: String {
        contactsAdded == 0 && messagesAdded == 0 ? "Nothing New" : "Restore Complete"
    }

    var message: String {
        var parts: [String] = []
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
///     audio/        every voice memo (.wav or .m4a)
///     photos/       contact photos, if any
///     images/       attached photos and GIFs
///     videos/       recorded videos (.mov / .mp4)
///     previews/     link preview images
///     themes/       custom theme wallpaper photos
///
/// Restoring is additive: it never deletes or overwrites what is already on
/// the phone, matches by ID so importing twice changes nothing, and reports
/// anything it had to skip.
@MainActor
enum BackupService {
    static let formatName = "delivered-export"
    /// v2 adds photos and GIFs (`image` in export.json, files under `images/`).
    /// v3–v5 added per-thread backgrounds, live themes, app-wide themes and
    /// link previews. v6 stores each conversation's Ditto theme id (`themeID`)
    /// and todo checklist state (`todoCompleted`). v7 adds custom themes and
    /// their wallpapers (`customThemes`, `themes/`). v8 adds videos (`video`,
    /// `videos/`) and message reminders (`reminderAt`); older v1–v7 files still
    /// restore, ignoring the retired background/app-theme fields.
    static let formatVersion = 8
    static let oldestReadableVersion = 1

    // MARK: - Export

    static func export(from context: ModelContext) throws -> URL {
        let contacts = try context.fetch(FetchDescriptor<Contact>(sortBy: [SortDescriptor(\.createdAt)]))
        let exportedAt = Date()

        var manifestContacts: [BackupContact] = []
        var photoEntries: [ZipArchive.Entry] = []
        var audioEntries: [ZipArchive.Entry] = []
        var imageEntries: [ZipArchive.Entry] = []
        var videoEntries: [ZipArchive.Entry] = []
        var previewEntries: [ZipArchive.Entry] = []
        var themeEntries: [ZipArchive.Entry] = []

        for contact in contacts {
            var photoPath: String?
            if let data = contact.photoData, !data.isEmpty {
                let path = "photos/\(contact.id.uuidString).\(photoExtension(for: data))"
                photoPath = path
                photoEntries.append(.init(name: path, data: data))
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
                var videoPath: String?
                if let fileName = message.videoFileName {
                    let url = VideoFiles.url(for: fileName)
                    if let data = try? Data(contentsOf: url) {
                        let path = "videos/\(fileName)"
                        videoPath = path
                        videoEntries.append(.init(name: path, data: data))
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
                let checkedTodos = message.todoList == nil || message.todoCheckedIndices.isEmpty
                    ? nil
                    : message.todoCheckedIndices.sorted()
                exportedMessages.append(BackupMessage(
                    id: message.id.uuidString,
                    createdAt: isoString(from: message.createdAt),
                    text: message.text,
                    transcript: message.transcript,
                    audio: audioPath,
                    duration: message.duration,
                    wasInterrupted: message.wasInterrupted,
                    image: imagePath,
                    video: videoPath,
                    videoWidth: message.videoFileName == nil ? nil : message.videoWidth,
                    videoHeight: message.videoFileName == nil ? nil : message.videoHeight,
                    reminderAt: message.reminderAt.map { isoString(from: $0) },
                    linkPreview: exportedPreview,
                    linkPreviewImage: previewImagePath,
                    todoCompleted: checkedTodos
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
                themeID: {
                    let current = AppTheme.resolved(id: contact.themeID)
                    return current.isGlass ? nil : current.id
                }(),
                messages: exportedMessages
            ))
        }

        let customThemes = CustomThemeStore.shared.themes
        var exportedWallpapers = Set<String>()
        for theme in customThemes {
            guard let fileName = theme.backgroundPhotoFileName,
                  ThemeWallpaperFiles.isSafeFileName(fileName),
                  exportedWallpapers.insert(fileName).inserted,
                  let data = ThemeWallpaperFiles.data(for: fileName) else { continue }
            themeEntries.append(.init(name: "themes/\(fileName)", data: data))
        }

        let manifest = BackupFile(
            format: formatName,
            version: formatVersion,
            exportedAt: isoString(from: exportedAt),
            contacts: manifestContacts,
            customThemes: customThemes.isEmpty ? nil : customThemes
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
        entries.append(contentsOf: videoEntries)
        entries.append(contentsOf: previewEntries)
        entries.append(contentsOf: themeEntries)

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
        try VideoFiles.prepareDirectory()
        try LinkPreviewFiles.prepareDirectory()
        try ThemeWallpaperFiles.prepareDirectory()

        restoreCustomThemes(from: manifest, entries: entries)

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
                    themeID: exportedContact.themeID,
                    isPinned: exportedContact.isPinned,
                    createdAt: isoDate(from: exportedContact.createdAt) ?? Date()
                )
                created.id = contactID
                if restoredEmoji == nil,
                   let photoPath = exportedContact.photo,
                   let photo = entries[photoPath] {
                    created.photoData = photo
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

                var videoFileName: String?
                if let videoPath = exportedMessage.video {
                    guard let video = entries[videoPath] else {
                        summary.skippedInvalid += 1
                        continue
                    }
                    let candidate = URL(fileURLWithPath: videoPath).lastPathComponent
                    let ext = (candidate as NSString).pathExtension.lowercased()
                    let supported = ["mov", "mp4", "m4v"].contains(ext)
                    let fileName = (isSafeFileName(candidate) && supported)
                        ? candidate
                        : VideoFiles.newFileName(extension: supported ? ext : "mov")
                    let destination = VideoFiles.url(for: fileName)
                    do {
                        try video.write(to: destination, options: .atomic)
                    } catch {
                        summary.skippedInvalid += 1
                        continue
                    }
                    VideoFiles.protect(destination)
                    videoFileName = fileName
                }

                let hasText = !(exportedMessage.text ?? "").isEmpty
                guard audioFileName != nil || imageFileName != nil || videoFileName != nil || hasText else {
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
                    videoFileName: videoFileName,
                    videoWidth: exportedMessage.videoWidth ?? 0,
                    videoHeight: exportedMessage.videoHeight ?? 0,
                    reminderAt: exportedMessage.reminderAt.flatMap(isoDate(from:)),
                    createdAt: isoDate(from: exportedMessage.createdAt) ?? Date(),
                    contact: contact
                )
                message.id = messageID
                message.linkPreview = restoredPreview
                if message.todoList != nil, let completed = exportedMessage.todoCompleted {
                    message.todoCheckedIndices = Set(completed)
                }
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
        Task { @MainActor in
            await ReminderScheduler.rescheduleUpcoming(in: context)
        }
        return summary
    }

    // MARK: - Helpers

    /// Restores custom themes additively before contacts so restored
    /// conversations can resolve them. Missing wallpaper photos fall back to
    /// the theme's solid background colour.
    private static func restoreCustomThemes(
        from manifest: BackupFile,
        entries: [String: Data]
    ) {
        let store = CustomThemeStore.shared
        for exported in manifest.customThemes ?? [] {
            guard exported.isCustom,
                  exported.core != nil,
                  exported.id.count > AppTheme.customPrefix.count,
                  store.theme(id: exported.id) == nil else { continue }

            var theme = exported
            if let photo = theme.backgroundPhotoFileName {
                if let data = entries["themes/\(photo)"],
                   ThemeWallpaperFiles.isSafeFileName(photo),
                   ImageFiles.dimensions(for: data) != nil {
                    let ext = ImageFiles.fileExtension(for: photo)
                    var fileName = photo
                    if ThemeWallpaperFiles.exists(fileName) {
                        fileName = ThemeWallpaperFiles.newFileName(extension: ext)
                    }
                    let destination = ThemeWallpaperFiles.url(for: fileName)
                    if (try? data.write(to: destination, options: .atomic)) != nil {
                        ThemeWallpaperFiles.protect(destination)
                        theme.backgroundPhotoFileName = fileName
                    } else {
                        theme.backgroundPhotoFileName = nil
                    }
                } else {
                    theme.backgroundPhotoFileName = nil
                }
            }
            store.restore(theme)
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
