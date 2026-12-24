import SwiftUI

/// Background colours for emoji avatars, in the spirit of the iPhone Contacts
/// emoji photo picker: a compact palette of named, vivid circles.
struct AvatarColorOption: Identifiable, Hashable {
    let id: String
    let name: String
    let color: Color
}

enum AvatarPalette {
    static let options: [AvatarColorOption] = [
        .init(id: "blue", name: "Blue", color: Color(red: 0.04, green: 0.52, blue: 0.98)),
        .init(id: "indigo", name: "Indigo", color: Color(red: 0.35, green: 0.34, blue: 0.84)),
        .init(id: "purple", name: "Purple", color: Color(red: 0.69, green: 0.32, blue: 0.87)),
        .init(id: "pink", name: "Pink", color: Color(red: 0.96, green: 0.25, blue: 0.53)),
        .init(id: "red", name: "Red", color: Color(red: 0.96, green: 0.25, blue: 0.21)),
        .init(id: "orange", name: "Orange", color: Color(red: 1.0, green: 0.58, blue: 0.0)),
        .init(id: "yellow", name: "Yellow", color: Color(red: 0.95, green: 0.76, blue: 0.06)),
        .init(id: "green", name: "Green", color: Color(red: 0.18, green: 0.78, blue: 0.35)),
        .init(id: "mint", name: "Mint", color: Color(red: 0.0, green: 0.78, blue: 0.75)),
        .init(id: "teal", name: "Teal", color: Color(red: 0.19, green: 0.69, blue: 0.78)),
        .init(id: "brown", name: "Brown", color: Color(red: 0.64, green: 0.52, blue: 0.40)),
        .init(id: "gray", name: "Gray", color: Color(red: 0.55, green: 0.56, blue: 0.58)),
    ]

    static let defaultID = "blue"

    static func option(for id: String?) -> AvatarColorOption {
        guard let id, let match = options.first(where: { $0.id == id }) else {
            return options[0]
        }
        return match
    }

    static func color(for id: String?) -> Color {
        option(for: id).color
    }

    /// Keeps one emoji grapheme (including multi-codepoint emoji) and rejects
    /// plain letters/whitespace so the avatar field only holds an emoji.
    static func sanitizedEmoji(_ input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "" }
        let string = String(first)
        guard string.unicodeScalars.contains(where: { $0.properties.isEmoji }) else {
            return ""
        }
        return string
    }

    /// Quick-pick grid; the text field still accepts any emoji from the
    /// system emoji keyboard.
    static let suggestedEmojis: [String] = [
        "🙂", "😊", "🥰", "😌", "🥹", "😔", "✨", "🌙",
        "☀️", "⭐️", "🌟", "💫", "❤️", "💙", "💜", "🤍",
        "🩷", "🌈", "🌸", "🌻", "🌿", "🍀", "🌊", "🏔️",
        "🕊️", "🙏", "🫂", "💌", "📖", "✍️", "🎵", "☕️",
        "🧸", "🐾", "🐶", "🐱", "🦋", "🐝", "🍎", "🌅",
        "🪐", "🔥", "🎂", "🏡", "🚲", "🎨", "📷", "🧿",
    ]
}
