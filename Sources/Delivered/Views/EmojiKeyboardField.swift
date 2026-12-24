import SwiftUI
import UIKit

/// Invisible capture field that asks iOS for the emoji keyboard when it becomes
/// first responder. It keeps its own text empty: each emoji the user taps is
/// handed to `emoji`, so choosing another emoji simply replaces the previous one.
struct EmojiKeyboardField: UIViewRepresentable {
    @Binding var emoji: String
    var placeholder = "Pick an emoji"

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> EmojiKeyboardTextField {
        let field = EmojiKeyboardTextField()
        field.delegate = context.coordinator
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )
        field.backgroundColor = .clear
        field.textColor = .clear
        field.tintColor = .clear
        field.font = .systemFont(ofSize: 28)
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.smartInsertDeleteType = .no
        field.returnKeyType = .done
        field.accessibilityLabel = "Emoji"
        field.accessibilityHint = "Opens the emoji keyboard. Choose any emoji."
        return field
    }

    func updateUIView(_ field: EmojiKeyboardTextField, context: Context) {
        context.coordinator.parent = self
        field.accessibilityValue = emoji.isEmpty ? "None" : emoji
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: EmojiKeyboardField

        init(_ parent: EmojiKeyboardField) {
            self.parent = parent
        }

        @objc func editingChanged(_ field: UITextField) {
            guard let text = field.text, !text.isEmpty else { return }
            let picked = EmojiKeyboardField.lastEmoji(in: text)
            // Clear the capture field so the next emoji tap is an independent input.
            field.text = ""
            if let picked, picked != parent.emoji {
                parent.emoji = picked
            }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return false
        }
    }

    /// Returns the last complete emoji grapheme in `text`, ignoring letters,
    /// spaces, or other non-emoji input.
    static func lastEmoji(in text: String) -> String? {
        var result: String?
        text.enumerateSubstrings(
            in: text.startIndex..<text.endIndex,
            options: .byComposedCharacterSequences
        ) { substring, _, _, _ in
            guard let substring else { return }
            let clean = AvatarPalette.sanitizedEmoji(substring)
            if !clean.isEmpty {
                result = clean
            }
        }
        return result
    }
}

/// UITextField whose input mode is the system emoji keyboard whenever one is
/// available, like the emoji fields in Apple's own apps.
final class EmojiKeyboardTextField: UITextField {
    override var textInputMode: UITextInputMode? {
        if let emojiMode = UITextInputMode.activeInputModes.first(where: { mode in
            guard let language = mode.primaryLanguage else { return false }
            return language.caseInsensitiveCompare("emoji") == .orderedSame
                || language.localizedCaseInsensitiveContains("emoji")
        }) {
            return emojiMode
        }
        return super.textInputMode
    }
}
