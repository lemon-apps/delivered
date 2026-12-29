import Foundation
import SwiftData
import UserNotifications

enum ReminderError: LocalizedError {
    case pastDate
    case notificationsDenied
    case saveFailed(String)
    case schedulingFailed(String)

    var errorDescription: String? {
        switch self {
        case .pastDate:
            return "Choose a time in the future for this reminder."
        case .notificationsDenied:
            return "Notifications are turned off for Delivered. Allow them in Settings → Delivered → Notifications to get reminders."
        case .saveFailed(let reason):
            return "The reminder couldn’t be saved: \(reason)"
        case .schedulingFailed(let reason):
            return "The reminder couldn’t be scheduled: \(reason)"
        }
    }
}

/// Schedules local notifications for message reminders. Nothing leaves the phone.
@MainActor
enum ReminderScheduler {
    static let identifierPrefix = "delivered.reminder."
    private static var center: UNUserNotificationCenter { .current() }

    static func identifier(for messageID: UUID) -> String {
        "\(identifierPrefix)\(messageID.uuidString)"
    }

    static func setReminder(
        at date: Date,
        for message: Message,
        contactName: String,
        in context: ModelContext
    ) async throws {
        guard date > Date() else { throw ReminderError.pastDate }

        let granted = await requestAuthorizationIfNeeded()
        guard granted else { throw ReminderError.notificationsDenied }

        let previous = message.reminderAt
        message.reminderAt = date
        do {
            try context.save()
        } catch {
            message.reminderAt = previous
            throw ReminderError.saveFailed(error.localizedDescription)
        }

        guard let request = notificationRequest(for: message, contactName: contactName) else {
            message.reminderAt = previous
            try? context.save()
            throw ReminderError.schedulingFailed("The reminder date is invalid.")
        }

        do {
            try await center.add(request)
        } catch {
            message.reminderAt = previous
            try? context.save()
            throw ReminderError.schedulingFailed(error.localizedDescription)
        }
        center.removeDeliveredNotifications(withIdentifiers: [identifier(for: message.id)])
    }

    static func removeReminder(for message: Message, in context: ModelContext) async throws {
        let previous = message.reminderAt
        message.reminderAt = nil
        do {
            try context.save()
        } catch {
            message.reminderAt = previous
            throw ReminderError.saveFailed(error.localizedDescription)
        }
        cancel(for: message.id)
    }

    /// Cancels pending and delivered notifications for a deleted message.
    static func cancel(for messageID: UUID) {
        let id = identifier(for: messageID)
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    /// Re-registers upcoming reminders after launch or restore, and clears any
    /// reminders whose time has already passed.
    static func rescheduleUpcoming(in context: ModelContext) async {
        let messages = (try? context.fetch(FetchDescriptor<Message>())) ?? []
        let now = Date()
        var active: [Message] = []
        var changed = false
        for message in messages {
            guard let reminderAt = message.reminderAt else { continue }
            if reminderAt > now {
                active.append(message)
            } else {
                message.reminderAt = nil
                changed = true
            }
        }
        if changed { try? context.save() }

        let settings = await center.notificationSettings()
        let allowed: Bool
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            allowed = true
        default:
            allowed = false
        }
        guard allowed else { return }
        for message in active {
            guard let contactName = message.contact?.name,
                  let request = notificationRequest(for: message, contactName: contactName) else { continue }
            try? await center.add(request)
        }
    }

    static func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .denied:
            return false
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        @unknown default:
            return false
        }
    }

    static func notificationRequest(for message: Message, contactName: String) -> UNNotificationRequest? {
        guard let date = message.reminderAt else { return nil }
        let content = UNMutableNotificationContent()
        content.title = "A message from \(contactName)"
        content.body = notificationBody(for: message)
        content.sound = .default
        content.threadIdentifier = "delivered.\(message.contact?.id.uuidString ?? "thread")"
        content.userInfo = [
            "contactID": message.contact?.id.uuidString ?? "",
            "messageID": message.id.uuidString,
        ]
        let components = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute, .second],
            from: date
        )
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(
            identifier: identifier(for: message.id),
            content: content,
            trigger: trigger
        )
    }

    static func notificationBody(for message: Message) -> String {
        if let transcript = message.transcript?.trimmingCharacters(in: .whitespacesAndNewlines),
           !transcript.isEmpty {
            return "Tap to revisit: “\(snippet(transcript))”"
        }
        if message.videoFileName != nil {
            return "Tap to watch the video you saved for today."
        }
        if message.audioFileName != nil {
            return "Tap to listen to the voice memo you saved for today."
        }
        if message.imageFileName != nil {
            return message.isGIF
                ? "Tap to see the GIF you saved for today."
                : "Tap to see the photo you saved for today."
        }
        if let text = message.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            return "Tap to read: “\(snippet(text))”"
        }
        return "Tap to open the message you saved for today."
    }

    /// Short label for the reminder sheet preview.
    static func summary(for message: Message) -> String {
        if message.videoFileName != nil {
            return "Video · \(durationText(message.duration))"
        }
        if message.audioFileName != nil {
            return "Voice memo · \(durationText(message.duration))"
        }
        if message.imageFileName != nil {
            return message.isGIF ? "GIF" : "Photo"
        }
        if let text = message.text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            if message.todoList != nil { return "To-do list" }
            return "Message · “\(snippet(text))”"
        }
        return "Message"
    }

    private static func snippet(_ text: String, limit: Int = 90) -> String {
        let flat = text
            .replacingOccurrences(of: "\n", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        if flat.count <= limit { return flat }
        return String(flat.prefix(limit - 1)) + "…"
    }
}
