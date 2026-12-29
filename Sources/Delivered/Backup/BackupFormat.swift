import Foundation

/// The JSON inside an export, plus the readable Markdown index.
/// Field names are stable and versioned: future versions can read older files.
struct BackupFile: Codable {
    var format: String
    var version: Int
    var exportedAt: String
    var contacts: [BackupContact]
    /// Custom Ditto-style themes created on this phone (v7+).
    var customThemes: [AppTheme]? = nil
}

struct BackupContact: Codable {
    var id: String
    var name: String
    var isPinned: Bool
    var createdAt: String
    /// e.g. "photos/<id>.jpg", or nil when there is no photo.
    var photo: String?
    /// An emoji avatar and its background colour id (Contacts-style avatar).
    var emoji: String?
    var emojiColor: String?
    /// Per-conversation Ditto theme id (v6). nil or missing means Glass.
    var themeID: String? = nil
    var messages: [BackupMessage]
}

struct BackupMessage: Codable {
    var id: String
    var createdAt: String
    /// Typed message body; nil for voice memos and photos.
    var text: String?
    var transcript: String?
    /// e.g. "audio/<id>.m4a", or nil for typed, photo and GIF messages.
    var audio: String?
    var duration: Double
    var wasInterrupted: Bool
    /// e.g. "images/<id>.jpg" or "images/<id>.gif", or nil when there is no picture.
    var image: String?
    /// e.g. "videos/<id>.mov", or nil when there is no video (v8+).
    var video: String? = nil
    var videoWidth: Int? = nil
    var videoHeight: Int? = nil
    /// When to send a local reminder notification, as ISO-8601 (v8+).
    var reminderAt: String? = nil
    /// OpenGraph preview for the first link in a typed message (v5+).
    var linkPreview: LinkPreview? = nil
    /// e.g. "previews/<id>.jpg" for the preview image.
    var linkPreviewImage: String? = nil
    /// Done item indexes for a `--` todo-list message (v6).
    var todoCompleted: [Int]? = nil
}

/// ISO-8601 with milliseconds, in UTC. Falls back to plain ISO-8601 when reading.
func isoString(from date: Date) -> String {
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return formatter.string(from: date)
}

func isoDate(from string: String) -> Date? {
    let fractional = ISO8601DateFormatter()
    fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = fractional.date(from: string) { return date }
    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    return plain.date(from: string)
}

/// Writes `index.md`: the same backup in words a person can read in any editor.
enum MarkdownIndex {
    static func render(_ backup: BackupFile) -> String {
        let local = DateFormatter()
        local.dateFormat = "yyyy-MM-dd HH:mm"
        let messageCount = backup.contacts.reduce(0) { $0 + $1.messages.count }

        var lines: [String] = []
        lines.append("# Delivered export")
        lines.append("")
        lines.append("Exported \(backup.exportedAt)")
        lines.append("")
        lines.append("\(backup.contacts.count) \(backup.contacts.count == 1 ? "person" : "people") · \(messageCount) \(messageCount == 1 ? "entry" : "entries")")
        lines.append("")

        if let themes = backup.customThemes, !themes.isEmpty {
            lines.append("## Custom themes")
            lines.append("")
            for theme in themes {
                lines.append("- **\(theme.name)** — \(theme.summary)")
            }
            lines.append("")
        }

        for contact in backup.contacts {
            lines.append("## \(contact.name)")
            lines.append("")
            if let photo = contact.photo {
                lines.append("Photo: `\(photo)`")
                lines.append("")
            }
            if let emoji = contact.emoji, !emoji.isEmpty {
                let color = contact.emojiColor.map { " on \($0)" } ?? ""
                lines.append("Emoji avatar: \(emoji)\(color)")
                lines.append("")
            }
            if let themeID = contact.themeID, !themeID.isEmpty {
                let theme = backup.customThemes?.first(where: { $0.id == themeID })
                    ?? AppTheme.theme(id: themeID)
                if !theme.isGlass {
                    lines.append("Theme: \(theme.name)\(theme.isCustom ? " (custom)" : "") (\(theme.fontChoice.title))")
                    lines.append("")
                }
            }
            if contact.messages.isEmpty {
                lines.append("_No messages yet._")
                lines.append("")
                continue
            }
            for message in contact.messages {
                let when = isoDate(from: message.createdAt).map { local.string(from: $0) } ?? message.createdAt
                if let image = message.image {
                    let isGIF = image.lowercased().hasSuffix(".gif")
                    lines.append("- **\(when)** — \(isGIF ? "GIF" : "Photo") · `\(image)`")
                } else if let video = message.video {
                    lines.append("- **\(when)** — Video, \(durationText(message.duration)) · `\(video)`")
                    if let transcript = message.transcript, !transcript.isEmpty {
                        for part in transcript.split(separator: "\n", omittingEmptySubsequences: false) {
                            lines.append("  > \(part)")
                        }
                    }
                } else if let audio = message.audio {
                    var line = "- **\(when)** — Voice memo, \(durationText(message.duration)) · `\(audio)`"
                    if message.wasInterrupted { line += " · *Interrupted*" }
                    lines.append(line)
                    if let transcript = message.transcript, !transcript.isEmpty {
                        for part in transcript.split(separator: "\n", omittingEmptySubsequences: false) {
                            lines.append("  > \(part)")
                        }
                    }
                } else if let text = message.text, let todo = TodoList(text) {
                    lines.append("- **\(when)** — To-do")
                    let checked = Set(message.todoCompleted ?? [])
                    for item in todo.items {
                        lines.append("  - [\(checked.contains(item.index) ? "x" : " ")] \(item.text)")
                    }
                    if let preview = message.linkPreview {
                        let title = preview.title.map { " \($0) —" } ?? ""
                        lines.append("  Link preview:\(title) \(preview.url)")
                    }
                } else if let text = message.text {
                    let flat = text.replacingOccurrences(of: "\n", with: "\n  ")
                    lines.append("- **\(when)** — Message: \(flat)")
                    if let preview = message.linkPreview {
                        let title = preview.title.map { " \($0) —" } ?? ""
                        lines.append("  Link preview:\(title) \(preview.url)")
                    }
                }
                if let reminderAt = message.reminderAt,
                   let reminderDate = isoDate(from: reminderAt) {
                    lines.append("  Reminder: \(local.string(from: reminderDate))")
                }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }
}
