import Combine
import Foundation
import UIKit
import UserNotifications

/// A pending navigation request from tapping a reminder notification.
@MainActor
final class ReminderRouter: ObservableObject {
    struct Route: Equatable, Identifiable, Sendable {
        let contactID: UUID
        let messageID: UUID
        var id: String { "\(contactID.uuidString)-\(messageID.uuidString)" }
    }

    static let shared = ReminderRouter()
    @Published var route: Route?
}

/// Hosts the notification delegate so tapping a reminder opens the right thread.
@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let info = response.notification.request.content.userInfo
        if let contactString = info["contactID"] as? String,
           let messageString = info["messageID"] as? String,
           let contactID = UUID(uuidString: contactString),
           let messageID = UUID(uuidString: messageString) {
            let route = ReminderRouter.Route(contactID: contactID, messageID: messageID)
            Task { @MainActor in
                ReminderRouter.shared.route = route
            }
        }
        completionHandler()
    }
}
