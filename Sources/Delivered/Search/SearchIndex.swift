import Foundation

struct SearchResult: Identifiable {
    let contact: Contact
    let message: Message
    var id: UUID { message.id }
}

/// Matches a query against every message in the library.
///
/// Every whitespace-separated term must appear (case- and accent-insensitive)
/// in the typed text, the transcript, the person's name, or the message's date.
/// Dates match in several forms: "December 23", "Dec 23", "12/23/26",
/// "2026-12-23", "today", "yesterday", and the time.
@MainActor
enum SearchIndex {
    static func results(in contacts: [Contact], query: String) -> [SearchResult] {
        let terms = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !terms.isEmpty else { return [] }

        var found: [SearchResult] = []
        for contact in contacts {
            for message in contact.messages ?? [] {
                let haystack = searchableText(for: message, contactName: contact.name)
                if terms.allSatisfy({ term in
                    haystack.range(of: term, options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive]) != nil
                }) {
                    found.append(SearchResult(contact: contact, message: message))
                }
            }
        }
        return found.sorted { a, b in
            if a.message.createdAt != b.message.createdAt {
                return a.message.createdAt > b.message.createdAt
            }
            return a.message.id.uuidString < b.message.id.uuidString
        }
    }

    static func searchableText(for message: Message, contactName: String) -> String {
        var parts: [String] = [contactName]
        if let text = message.text, !text.isEmpty {
            parts.append(text)
        }
        if let transcript = message.transcript, !transcript.isEmpty {
            parts.append(transcript)
        }
        if let imageFileName = message.imageFileName {
            parts.append(ImageFiles.isGIF(fileName: imageFileName) ? "gif animated photo" : "photo")
        }
        if message.videoFileName != nil {
            parts.append("video movie clip")
        }
        parts.append(contentsOf: dateStrings(for: message.createdAt))
        return parts.joined(separator: "\n")
    }

    static func dateStrings(for date: Date) -> [String] {
        let locale = Locale.current
        let calendar = Calendar.current
        var strings: [String] = []

        let styles: [DateFormatter.Style] = [.full, .long, .medium, .short]
        for style in styles {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.dateStyle = style
            formatter.timeStyle = .none
            strings.append(formatter.string(from: date))
        }

        let time = DateFormatter()
        time.locale = locale
        time.dateStyle = .none
        time.timeStyle = .short
        strings.append(time.string(from: date))

        let iso = DateFormatter()
        iso.locale = Locale(identifier: "en_US_POSIX")
        iso.dateFormat = "yyyy-MM-dd"
        strings.append(iso.string(from: date))
        iso.dateFormat = "yyyy/MM/dd"
        strings.append(iso.string(from: date))

        if calendar.isDateInToday(date) { strings.append("today") }
        if calendar.isDateInYesterday(date) { strings.append("yesterday") }
        return strings
    }
}
