import SwiftData
import SwiftUI
import UIKit

/// A typed message written with the `--` shorthand, shown as a tappable
/// checklist inside a sent bubble. Tap an item to strike it through; tap
/// again to undo. Completion state is saved with the message.
struct TodoBubble: View {
    let message: Message
    let todo: TodoList
    var linkPreview: LinkPreview? = nil
    let onCopy: () -> Void
    let onRemind: () -> Void
    let onSelect: () -> Void
    let onDelete: () -> Void

    @Environment(\.appTheme) private var theme
    @Environment(\.modelContext) private var context

    private var checked: Set<Int> { message.todoCheckedIndices }

    var body: some View {
        VStack(alignment: .trailing, spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                ForEach(todo.items) { item in
                    let done = checked.contains(item.index)
                    Button {
                        toggle(item.index)
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(theme.bubbleForegroundColor.opacity(done ? 1 : 0.72))
                            Text(item.text)
                                .themeFont(.body)
                                .strikethrough(done, color: theme.bubbleForegroundColor.opacity(0.85))
                                .foregroundStyle(theme.bubbleForegroundColor.opacity(done ? 0.62 : 1))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.text)
                    .accessibilityValue(done ? "Done" : "Not done")
                    .accessibilityHint("Double tap to \(done ? "mark not done" : "mark done")")
                }

                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Text(message.createdAt, style: .time)
                        .themeFont(.caption2)
                        .foregroundStyle(theme.bubbleForegroundColor.opacity(0.78))
                }
                .padding(.top, 2)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(minWidth: 190, maxWidth: 286, alignment: .leading)
            .background(BubbleBackground())

            if let linkPreview {
                LinkPreviewCard(preview: linkPreview)
            }
        }
        .contextMenu {
            Button(action: onCopy) {
                Label("Copy Message", systemImage: "doc.on.doc")
            }
            .tint(.primary)
            Button(action: onRemind) {
                Label(message.hasUpcomingReminder ? "Edit Reminder" : "Remind", systemImage: "bell")
            }
            .tint(.primary)
            Button(action: onSelect) {
                Label("Select", systemImage: "checkmark.circle")
            }
            .tint(.primary)
            Button(role: .destructive, action: onDelete) {
                Label("Delete Message", systemImage: "trash")
            }
            .tint(.red)
        }
        .accessibilityElement(children: .contain)
    }

    private func toggle(_ index: Int) {
        UISelectionFeedbackGenerator().selectionChanged()
        withAnimation(.snappy(duration: 0.22)) {
            message.toggleTodo(at: index)
        }
        try? context.save()
    }
}
