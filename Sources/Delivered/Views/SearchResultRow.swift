import SwiftUI

struct SearchResultRow: View {
    let result: SearchResult

    var body: some View {
        HStack(spacing: 12) {
            ContactAvatar(contact: result.contact, size: 40)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(result.contact.name)
                        .themeFont(.subheadline, weight: .semibold)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    dateText
                }
                Text(result.message.previewText)
                    .themeFont(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var dateText: some View {
        let date = result.message.createdAt
        Group {
            if Calendar.current.isDateInToday(date) {
                Text(date, style: .time)
            } else {
                Text(date, format: .dateTime.month(.abbreviated).day())
            }
        }
        .themeFont(.caption)
        .foregroundStyle(.secondary)
    }
}
