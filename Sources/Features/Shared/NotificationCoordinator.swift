import Foundation
import Observation

/// Keeps the scheduled reminders in step with the subscriptions and the user's settings.
@MainActor
@Observable
final class NotificationCoordinator {
    private(set) var settings: NotificationSettings
    private(set) var authorization: NotificationAuthorization = .notDetermined

    private let store: AppStore
    private let scheduler: any NotificationScheduler
    private let settingsStore: NotificationSettingsStore
    private let nowProvider: @MainActor () -> Date
    private let calendar: Calendar

    init(
        store: AppStore,
        scheduler: any NotificationScheduler,
        settingsStore: NotificationSettingsStore,
        now: @escaping @MainActor () -> Date = { Date.now },
        calendar: Calendar = .current
    ) {
        self.store = store
        self.scheduler = scheduler
        self.settingsStore = settingsStore
        self.nowProvider = now
        self.calendar = calendar
        self.settings = settingsStore.load()
    }

    /// Call at launch and whenever the app comes to the foreground.
    func start() async {
        authorization = await scheduler.authorization()
        await reschedule()
    }

    /// Asks for permission the first time it makes sense (after the user added something).
    /// Does nothing when reminders are off or the question was already answered.
    func requestPermissionIfNeeded() async {
        guard settings.isEnabled else { return }
        authorization = await scheduler.authorization()
        guard authorization == .notDetermined else { return }
        let granted = await scheduler.requestAuthorization()
        authorization = granted ? .authorized : .denied
        await reschedule()
    }

    /// Applies a settings change, saves it and plans again.
    func update(_ change: (inout NotificationSettings) -> Void) async {
        var updated = settings
        change(&updated)
        updated.daysBefore = Array(Set(updated.daysBefore)).sorted()
        updated.hour = min(max(updated.hour, 0), 23)
        updated.minute = min(max(updated.minute, 0), 59)
        guard updated != settings else { return }
        settings = updated
        settingsStore.save(updated)
        if updated.isEnabled { await requestPermissionIfNeeded() }
        await reschedule()
    }

    /// Plans again from the current subscriptions and settings.
    /// With reminders off, or without permission, it clears whatever was scheduled.
    func reschedule() async {
        let planned: [PlannedNotification]
        // Demo data must never leave reminders on the device.
        if settings.isEnabled, authorization == .authorized, !store.isMockData {
            planned = ChargeScheduler.plan(
                subscriptions: store.subscriptions,
                settings: settings,
                now: nowProvider(),
                calendar: calendar
            )
        } else {
            planned = []
        }
        do {
            try await scheduler.replaceScheduled(with: planned)
        } catch {
            store.lastError = String(localized: "Reminders could not be scheduled. \(error.localizedDescription)")
        }
    }
}
