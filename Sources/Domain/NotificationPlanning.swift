import Foundation

/// What the user chose on the Reminders screen. Stored on the device, not in the subscription database.
struct NotificationSettings: Codable, Equatable, Sendable {
    var isEnabled = true
    /// How many days before a charge to remind. 0 means on the day itself.
    var daysBefore: [Int] = [3, 1]
    var hour = 9
    var minute = 0

    /// The choices offered in the UI.
    static let availableDays = [0, 1, 3, 7]
}

/// One local notification that should exist, described without any system types.
struct PlannedNotification: Identifiable, Hashable, Sendable {
    /// Stable: the same reminder always gets the same id, so re-planning replaces instead of duplicating.
    let id: String
    let subscriptionID: Subscription.ID
    let fireDate: Date
    let title: String
    let body: String
}

enum NotificationAuthorization: Equatable, Sendable {
    case notDetermined, denied, authorized
}

/// The system side of notifications. `UserNotificationScheduler` implements it; tests use a fake.
@MainActor
protocol NotificationScheduler: AnyObject {
    func authorization() async -> NotificationAuthorization
    /// Shows the system permission prompt. Returns whether it was granted.
    func requestAuthorization() async -> Bool
    /// Makes exactly `notifications` the set of scheduled reminders.
    func replaceScheduled(with notifications: [PlannedNotification]) async throws
}

/// Decides which reminders should be scheduled. Pure: no system calls, no clock.
///
/// iOS keeps at most 64 pending local notifications, so this plans a rolling window:
/// the next few charges of every subscription, capped, earliest first. The window is
/// planned again whenever data changes and whenever the app comes to the foreground.
enum ChargeScheduler {
    /// Stays under the system limit of 64 pending notifications.
    static let maxNotifications = 60
    /// How many upcoming charges of each subscription get reminders.
    static let occurrencesPerSubscription = 2

    static func plan(
        subscriptions: [Subscription],
        settings: NotificationSettings,
        now: Date,
        calendar: Calendar
    ) -> [PlannedNotification] {
        let days = Set(settings.daysBefore.filter { $0 >= 0 }).sorted()
        guard settings.isEnabled, !days.isEmpty else { return [] }

        var planned: [PlannedNotification] = []
        // Paused and cancelled subscriptions are not tracked, so they get no reminders.
        for subscription in subscriptions where subscription.status == .active {
            let charges = subscription.upcomingCharges(
                count: occurrencesPerSubscription, onOrAfter: now, calendar: calendar
            )
            for charge in charges {
                let chargeDay = calendar.startOfDay(for: charge)
                // The charge that ends a trial gets its own reminder instead of the usual ones.
                if let trialEnd = subscription.trialEndDate, calendar.isDate(trialEnd, inSameDayAs: chargeDay) {
                    if let reminder = trialReminder(for: subscription, trialEnd: chargeDay, settings: settings, now: now, calendar: calendar) {
                        planned.append(reminder)
                    }
                    continue
                }
                for daysBefore in days {
                    guard
                        let day = calendar.date(byAdding: .day, value: -daysBefore, to: chargeDay),
                        let fire = calendar.date(bySettingHour: settings.hour, minute: settings.minute, second: 0, of: day),
                        fire > now
                    else { continue }

                    planned.append(
                        PlannedNotification(
                            id: identifier(for: subscription, chargeDay: chargeDay, daysBefore: daysBefore, calendar: calendar),
                            subscriptionID: subscription.id,
                            fireDate: fire,
                            title: subscription.name,
                            body: body(for: subscription, daysBefore: daysBefore)
                        )
                    )
                }
            }
        }

        return Array(planned.sorted { ($0.fireDate, $0.id) < ($1.fireDate, $1.id) }.prefix(maxNotifications))
    }

    /// The day before the trial ends, or on the day if that moment has passed.
    private static func trialReminder(
        for subscription: Subscription, trialEnd: Date, settings: NotificationSettings, now: Date, calendar: Calendar
    ) -> PlannedNotification? {
        for daysBefore in [1, 0] {
            guard
                let day = calendar.date(byAdding: .day, value: -daysBefore, to: trialEnd),
                let fire = calendar.date(bySettingHour: settings.hour, minute: settings.minute, second: 0, of: day),
                fire > now
            else { continue }
            let price = subscription.price.asCurrency(subscription.currency)
            let body = daysBefore == 1
                ? String(localized: "Free trial ends tomorrow. Cancel before then to avoid paying \(price).")
                : String(localized: "Free trial ends today. Cancel now to avoid paying \(price).")
            return PlannedNotification(
                id: "\(identifier(for: subscription, chargeDay: trialEnd, daysBefore: daysBefore, calendar: calendar)).trial",
                subscriptionID: subscription.id,
                fireDate: fire,
                title: subscription.name,
                body: body
            )
        }
        return nil
    }

    private static func identifier(
        for subscription: Subscription, chargeDay: Date, daysBefore: Int, calendar: Calendar
    ) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: chargeDay)
        let date = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        return "renew.\(subscription.id.uuidString).\(date).\(daysBefore)"
    }

    private static func body(for subscription: Subscription, daysBefore: Int) -> String {
        let price = subscription.price.asCurrency(subscription.currency)
        return switch daysBefore {
        case 0: String(localized: "\(price) will be charged today.")
        case 1: String(localized: "\(price) will be charged tomorrow.")
        default: String(localized: "\(price) will be charged in \(daysBefore) days.")
        }
    }
}
