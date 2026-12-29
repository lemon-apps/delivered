import SwiftUI

/// Sheet for choosing when to be reminded about a message.
struct ReminderSheet: View {
    let message: Message
    let contactName: String
    let onSet: (Date) -> Void
    let onRemove: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.appTheme) private var theme
    @State private var date: Date
    private let hadExistingReminder: Bool

    init(
        message: Message,
        contactName: String,
        onSet: @escaping (Date) -> Void,
        onRemove: @escaping () -> Void
    ) {
        self.message = message
        self.contactName = contactName
        self.onSet = onSet
        self.onRemove = onRemove
        let existing = message.reminderAt.flatMap { $0 > Date() ? $0 : nil }
        self.hadExistingReminder = existing != nil
        self._date = State(initialValue: existing ?? Self.defaultDate())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "bell.badge.fill")
                            .font(.title3)
                            .foregroundStyle(Palette.pin)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(contactName)
                                .themeFont(.subheadline, weight: .semibold)
                            Text(ReminderScheduler.summary(for: message))
                                .themeFont(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Section("Quick Pick") {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 98), spacing: 8, alignment: .leading)],
                        alignment: .leading,
                        spacing: 8
                    ) {
                        quickButton("In 1 hour") {
                            Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
                        }
                        quickButton("Tonight") { Self.tonight() }
                        quickButton("Tomorrow") { Self.tomorrowMorning() }
                        quickButton("Next week") {
                            Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date().addingTimeInterval(7 * 86_400)
                        }
                        quickButton("In 1 year") {
                            Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date().addingTimeInterval(365 * 86_400)
                        }
                    }
                    .padding(.vertical, 2)
                }

                Section("When") {
                    DatePicker(
                        "Date & Time",
                        selection: $date,
                        in: Date()...,
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .themeFont(.body)
                }

                Section {
                    Button {
                        onSet(date)
                        dismiss()
                    } label: {
                        Text(hadExistingReminder ? "Update Reminder" : "Set Reminder")
                            .themeFont(.body, weight: .semibold)
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(date <= Date())
                    .accessibilityLabel(hadExistingReminder ? "Update reminder" : "Set reminder")

                    if hadExistingReminder {
                        Button(role: .destructive) {
                            onRemove()
                            dismiss()
                        } label: {
                            Text("Remove Reminder")
                                .frame(maxWidth: .infinity)
                        }
                        .accessibilityLabel("Remove reminder")
                    }
                }
            }
            .navigationTitle("Remind Me")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .tint(theme.isGlass ? Palette.bubble : theme.accentColor)
        }
        .presentationDetents([.large])
    }

    private func quickButton(_ title: String, date makeDate: @escaping () -> Date) -> some View {
        Button(title) {
            date = makeDate()
        }
        .buttonStyle(.plain)
        .themeFont(.subheadline, weight: .semibold)
        .foregroundStyle(theme.isGlass ? Palette.bubble : theme.textColor)
        .lineLimit(1)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            Capsule().fill((theme.isGlass ? Palette.bubble : theme.accentColor).opacity(0.14))
        )
    }

    private static func defaultDate() -> Date {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(86_400)
        return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
    }

    private static func tonight() -> Date {
        let calendar = Calendar.current
        let now = Date()
        var candidate = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now) ?? now.addingTimeInterval(3600)
        if candidate <= now {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now.addingTimeInterval(86_400)
            candidate = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        }
        return candidate
    }

    private static func tomorrowMorning() -> Date {
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(86_400)
        var candidate = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow
        if candidate <= Date() { candidate = tomorrow.addingTimeInterval(3600) }
        return candidate
    }
}
