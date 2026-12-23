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
    var isPinned: Bool = false
    var createdAt: Date = Date()

    @Relationship(inverse: \Message.contact)
    var messages: [Message]? = []

    init(name: String, photoData: Data? = nil, isPinned: Bool = false, createdAt: Date = Date()) {
        self.id = UUID()
        self.name = name
        self.photoData = photoData
        self.isPinned = isPinned
        self.createdAt = createdAt
        self.messages = []
    }
}

extension Contact {
    /// "Someone" -> "S", "Mary Ann" -> "MA".
    var initials: String {
        let words = name.split(separator: " ").prefix(2)
        let letters = words.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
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
    /// What a message reads as in a list or search result.
    var previewText: String {
        if let text, !text.isEmpty { return text }
        if let transcript = transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
           !transcript.isEmpty {
            return transcript
        }
        if audioFileName != nil { return "Voice memo · \(durationText(duration))" }
        return ""
    }
}
