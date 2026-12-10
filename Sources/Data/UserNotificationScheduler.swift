import Foundation
import UserNotifications

/// Registers planned reminders with the system as local notifications.
@MainActor
final class UserNotificationScheduler: NotificationScheduler {
    private let center: UNUserNotificationCenter
    private let calendar: Calendar

    init(center: UNUserNotificationCenter = .current(), calendar: Calendar = .current) {
        self.center = center
        self.calendar = calendar
    }

    func authorization() async -> NotificationAuthorization {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: return .notDetermined
        case .authorized, .provisional, .ephemeral: return .authorized
        case .denied: return .denied
        @unknown default: return .denied
        }
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func replaceScheduled(with notifications: [PlannedNotification]) async throws {
        // The app owns every pending notification, so replacing means clearing and adding again.
        // Ids are stable, so a repeated call never leaves duplicates.
        center.removeAllPendingNotificationRequests()
        for notification in notifications {
            let content = UNMutableNotificationContent()
            content.title = notification.title
            content.body = notification.body
            content.sound = .default
            content.threadIdentifier = "renew.charges"
            content.userInfo = ["subscriptionID": notification.subscriptionID.uuidString]

            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: notification.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try await center.add(UNNotificationRequest(identifier: notification.id, content: content, trigger: trigger))
        }
    }
}
