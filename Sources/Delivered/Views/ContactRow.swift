import SwiftUI

/// One row in the conversation list, Messages-style:
/// avatar, name, last message preview and date.
struct ContactRow: View {
    let contact: Contact

    var body: some View {
        HStack(spacing: 12) {
            ContactAvatar(contact: contact, size: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(contact.name)
                    .font(.body.weight(.semibold))
                    .lineLimit(1)
                Text(contact.previewText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                dateText
                if contact.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundStyle(Palette.bubble.opacity(0.85))
                }
            }
        }
        .padding(.vertical, 5)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var dateText: some View {
        let date = contact.lastActivityAt
        Group {
            if Calendar.current.isDateInToday(date) {
                Text(date, style: .time)
            } else {
                Text(date, format: .dateTime.month(.abbreviated).day())
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}
