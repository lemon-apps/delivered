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
    /// For a todo-list message: JSON array of the zero-based item indexes the
    /// person has tapped as done. Strikethrough state survives relaunch.
    var todoCheckedData: Data? = nil

    /// File name inside Documents/Images for a photo or GIF; nil otherwise.
    var imageFileName: String?
    /// Pixel dimensions of the photo or GIF, for steady layout before it loads.
    var imageWidth: Int = 0
    var imageHeight: Int = 0

    /// File name inside Documents/Videos for a recorded video; nil otherwise.
    var videoFileName: String?
    /// Pixel dimensions of the video, for steady layout before its thumbnail loads.
    var videoWidth: Int = 0
    var videoHeight: Int = 0

    /// When to send a local reminder notification about this message; nil if none.
    var reminderAt: Date? = nil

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
        videoFileName: String? = nil,
        videoWidth: Int = 0,
        videoHeight: Int = 0,
        reminderAt: Date? = nil,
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
        self.videoFileName = videoFileName
        self.videoWidth = videoWidth
        self.videoHeight = videoHeight
        self.reminderAt = reminderAt
        self.contact = contact
    }
}

extension Message {
    /// Zero-based todo item indexes currently struck through.
    var todoCheckedIndices: Set<Int> {
        get {
            guard let todoCheckedData,
                  let indexes = try? JSONDecoder().decode([Int].self, from: todoCheckedData) else {
                return []
            }
            return Set(indexes)
        }
        set {
            let cleaned = newValue.filter { $0 >= 0 }.sorted()
            if cleaned.isEmpty {
                todoCheckedData = nil
            } else {
                todoCheckedData = try? JSONEncoder().encode(cleaned)
            }
        }
    }

    /// Toggles one todo item's strikethrough.
    func toggleTodo(at index: Int) {
        var checked = todoCheckedIndices
        if checked.contains(index) {
            checked.remove(index)
        } else {
            checked.insert(index)
        }
        todoCheckedIndices = checked
    }

    /// The parsed checklist for a todo-list message, or nil for anything else.
    var todoList: TodoList? {
        guard let text else { return nil }
        return TodoList(text)
    }

    /// True when the message has a reminder scheduled in the future.
    var hasUpcomingReminder: Bool {
        guard let reminderAt else { return false }
        return reminderAt > Date()
    }
}
