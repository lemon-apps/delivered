import Foundation
import SwiftData

/// One thing you sent: a voice memo, a typed message, or both a memo and
/// its transcript. There is no incoming direction — only what you sent.
///
/// Like `Contact`, every property has a default and the relationship is
/// optional so iCloud (CloudKit) sync can be added later without reshaping
/// the model.
@Model
final class Message {
    var id: UUID = UUID()
    var createdAt: Date = Date()

    /// File name inside Documents/Memos for a voice memo; nil for typed text.
    var audioFileName: String?
    /// Length of the audio in seconds; 0 for typed text.
    var duration: TimeInterval = 0

    /// Typed message body; nil for a voice memo.
    var text: String?
    /// On-device transcription of a voice memo; filled in at Milestone 7.
    var transcript: String?
    /// True when a call, Siri, or locking stopped the recording early (Milestone 9).
    var wasInterrupted: Bool = false

    /// JSON-encoded `LinkPreview` for the first link in a typed message.
    var linkPreviewData: Data? = nil

    /// File name inside Documents/Images for a photo or GIF; nil otherwise.
    var imageFileName: String?
    /// Pixel dimensions of the photo or GIF, for steady layout before it loads.
    var imageWidth: Int = 0
    var imageHeight: Int = 0

    var contact: Contact?

    init(
        audioFileName: String? = nil,
        duration: TimeInterval = 0,
        text: String? = nil,
        transcript: String? = nil,
        wasInterrupted: Bool = false,
        imageFileName: String? = nil,
        imageWidth: Int = 0,
        imageHeight: Int = 0,
        createdAt: Date = Date(),
        contact: Contact? = nil
    ) {
        self.id = UUID()
        self.createdAt = createdAt
        self.audioFileName = audioFileName
        self.duration = duration
        self.text = text
        self.transcript = transcript
        self.wasInterrupted = wasInterrupted
        self.imageFileName = imageFileName
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.contact = contact
    }
}
