import Foundation

/// The todo-list shorthand: a typed message whose non-empty lines each start
/// with `--` becomes a checklist bubble.
///
///     -- Water the plants
///     -- Call Mom
///
/// Every non-empty line has to be an item; otherwise the message stays plain
/// text. Each item can be tapped in the thread to toggle its strikethrough.
struct TodoList: Equatable, Sendable {
    struct Item: Identifiable, Equatable, Sendable {
        /// Zero-based position in the message's checklist.
        let index: Int
        let text: String
        var id: Int { index }
    }

    let items: [Item]

    init?(_ text: String) {
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }

        var parsed: [Item] = []
        for line in lines {
            guard let body = Self.itemText(from: line) else { return nil }
            parsed.append(Item(index: parsed.count, text: body))
        }
        items = parsed
    }

    /// Accepts the typed `--` shorthand and iOS Smart Punctuation's
    /// substitutions for it (an em dash `—` or en dash `–`), so checklists
    /// work with the real iPhone keyboard as well as pasted text.
    private static func itemText(from line: String) -> String? {
        let marker: String
        if line.hasPrefix("--") {
            marker = "--"
        } else if line.hasPrefix("—") {
            marker = "—"
        } else if line.hasPrefix("–") {
            marker = "–"
        } else {
            return nil
        }
        let body = line.dropFirst(marker.count).trimmingCharacters(in: .whitespaces)
        return body.isEmpty ? nil : body
    }
}
