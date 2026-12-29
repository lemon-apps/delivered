import Foundation
import SwiftData

/// A person you talk to: God, a parent who has passed, a friend.
///
/// Shaped to stay compatible with iCloud (CloudKit) later:
/// every property has a default, the relationship is optional,
/// and there are no unique constraints.
@Model
final class Contact {
    var id: UUID = UUID()
    var name: String = ""
    @Attribute(.externalStorage) var photoData: Data?
    /// An emoji avatar shown on a coloured circle (photoData stays nil when set).
    var avatarEmoji: String?
    /// Which `AvatarPalette` colour sits behind `avatarEmoji`.
    var avatarColorID: String?
    /// Legacy data from the earlier per-thread background feature. Ignored now
    /// and kept only so existing stores migrate without losing the column.
    var backgroundData: Data? = nil
    /// The conversation's chosen theme id (`AppTheme`), or nil for Glass, the
    /// default iOS glass look. Optional with a default to stay CloudKit-friendly.
    var themeID: String? = nil
    var isPinned: Bool = false
    var createdAt: Date = Date()

    @Relationship(inverse: \Message.contact)
    var messages: [Message]? = []

    init(
        name: String,
        photoData: Data? = nil,
        avatarEmoji: String? = nil,
        avatarColorID: String? = nil,
        themeID: String? = nil,
        isPinned: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = UUID()
        self.name = name
        self.photoData = photoData
        self.avatarEmoji = avatarEmoji
        self.avatarColorID = avatarColorID
        self.themeID = AppTheme.storedID(for: themeID)
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.messages = []
    }
}

extension Contact {
    private static let minorWords: Set<String> = [
        "a", "an", "and", "at", "for", "in", "of", "on", "the", "to", "with",
    ]

    /// "Someone" -> "S", "Mary Ann" -> "MA", "Note to Self" -> "NS".
    static func initials(for name: String) -> String {
        let words = name.split(separator: " ").map(String.init)
        let meaningful = words.filter { !minorWords.contains($0.lowercased()) }
        let source = meaningful.isEmpty ? words : meaningful
        let letters = source.prefix(2).compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var initials: String {
        Contact.initials(for: name)
    }

    /// When this thread was last used; threads float to the top by this.
    var lastActivityAt: Date {
        (messages ?? []).map(\.createdAt).max() ?? createdAt
    }

    var lastMessage: Message? {
        (messages ?? []).max { $0.createdAt < $1.createdAt }
    }

    /// One line under the name in the conversation list.
    var previewText: String {
        guard let message = lastMessage else { return "No messages yet" }
        let preview = message.previewText
        return preview.isEmpty ? "No messages yet" : preview
    }
}

extension Message {
    var isPhotoOrGIF: Bool { imageFileName != nil }
    var isGIF: Bool { imageFileName.map(ImageFiles.isGIF(fileName:)) ?? false }

    /// What a message reads as in a list or search result.
    var previewText: String {
        if let text, !text.isEmpty {
            if let todo = TodoList(text) {
                return "To-do · " + todo.items.map(\.text).joined(separator: " · ")
            }
            return text
        }
        if let transcript = transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
           !transcript.isEmpty {
            return transcript
        }
        if imageFileName != nil { return isGIF ? "GIF" : "Photo" }
        if videoFileName != nil { return "Video · \(durationText(duration))" }
        if audioFileName != nil {
            return wasInterrupted
                ? "Interrupted memo · \(durationText(duration))"
                : "Voice memo · \(durationText(duration))"
        }
        return ""
    }

    /// Aspect ratio for laying out a photo bubble, with a sensible fallback.
    var imageAspectRatio: CGFloat {
        guard imageWidth > 0, imageHeight > 0 else { return 4 / 3 }
        return CGFloat(imageWidth) / CGFloat(imageHeight)
    }

    /// Aspect ratio for laying out a video bubble, with a sensible fallback.
    var videoAspectRatio: CGFloat {
        guard videoWidth > 0, videoHeight > 0 else { return 3 / 4 }
        return CGFloat(videoWidth) / CGFloat(videoHeight)
    }
}
