import Foundation
import SwiftData

/// Deleting is permanent, so it lives in one place: database rows and audio
/// files go together. Callers must confirm with the person first.
@MainActor
enum Library {
    static func delete(contact: Contact, in context: ModelContext) {
        let messages = contact.messages ?? []
        for message in messages {
            removeAudio(for: message)
        }
        for message in messages {
            context.delete(message)
        }
        if let backgroundFileName = contact.background?.photoFileName {
            BackgroundFiles.remove(backgroundFileName)
        }
        context.delete(contact)
        try? context.save()
    }

    static func delete(message: Message, in context: ModelContext) {
        removeAudio(for: message)
        context.delete(message)
        try? context.save()
    }

    private static func removeAudio(for message: Message) {
        if let fileName = message.audioFileName {
            try? FileManager.default.removeItem(at: AudioFiles.url(for: fileName))
        }
        if let fileName = message.imageFileName {
            ImageFiles.remove(fileName)
        }
        if let fileName = message.linkPreview?.imageFileName {
            LinkPreviewFiles.remove(fileName)
        }
    }
}
