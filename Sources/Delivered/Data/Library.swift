import Foundation
import SwiftData

/// Deleting is permanent, so it lives in one place: database rows and audio
/// files go together. Callers must confirm with the person first.
@MainActor
enum Library {
    static func delete(contact: Contact, in context: ModelContext) {
        let messages = contact.messages ?? []
        for message in messages {
            removeMedia(for: message)
            ReminderScheduler.cancel(for: message.id)
        }
        for message in messages {
            context.delete(message)
        }
        context.delete(contact)
        try? context.save()
    }

    static func delete(message: Message, in context: ModelContext) {
        removeMedia(for: message)
        ReminderScheduler.cancel(for: message.id)
        context.delete(message)
        try? context.save()
    }

    private static func removeMedia(for message: Message) {
        if let fileName = message.audioFileName {
            try? FileManager.default.removeItem(at: AudioFiles.url(for: fileName))
        }
        if let fileName = message.videoFileName {
            VideoFiles.remove(fileName)
        }
        if let fileName = message.imageFileName {
            ImageFiles.remove(fileName)
        }
        if let fileName = message.linkPreview?.imageFileName {
            LinkPreviewFiles.remove(fileName)
        }
    }
}
