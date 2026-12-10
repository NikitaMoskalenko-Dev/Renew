import Foundation
import Observation

@MainActor
@Observable
final class RemindersViewModel {
    private let coordinator: NotificationCoordinator
    private let calendar: Calendar

    init(coordinator: NotificationCoordinator, calendar: Calendar = .current) {
        self.coordinator = coordinator
        self.calendar = calendar
    }

    var isEnabled: Bool { coordinator.settings.isEnabled }

    var options: [Int] { NotificationSettings.availableDays }

    func title(forDays days: Int) -> String {
        switch days {
        case 0: String(localized: "On the day")
        default: String(localized: "\(days) days before")
        }
    }

    func isSelected(days: Int) -> Bool {
        coordinator.settings.daysBefore.contains(days)
    }

    /// The reminder time as a date today, for a time picker.
    var reminderTime: Date {
        let settings = coordinator.settings
        return calendar.date(bySettingHour: settings.hour, minute: settings.minute, second: 0, of: Date.now) ?? Date.now
    }

    /// Something to tell the user about permission or an empty selection. `nil` when all is fine.
    var statusMessage: String? {
        guard isEnabled else { return nil }
        switch coordinator.authorization {
        case .denied:
            return String(localized: "Notifications are turned off for Renew in Settings, so no reminders will be sent.")
        case .notDetermined:
            return String(localized: "Renew will ask for permission to send reminders when you add your first subscription.")
        case .authorized:
            return coordinator.settings.daysBefore.isEmpty ? String(localized: "Choose at least one reminder, or none will be sent.") : nil
        }
    }

    var showsOpenSettings: Bool {
        isEnabled && coordinator.authorization == .denied
    }

    // MARK: Changes

    func setEnabled(_ enabled: Bool) async {
        await coordinator.update { $0.isEnabled = enabled }
    }

    func toggle(days: Int) async {
        await coordinator.update { settings in
            if settings.daysBefore.contains(days) {
                settings.daysBefore.removeAll { $0 == days }
            } else {
                settings.daysBefore.append(days)
            }
        }
    }

    func setTime(_ date: Date) async {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        await coordinator.update {
            $0.hour = parts.hour ?? 9
            $0.minute = parts.minute ?? 0
        }
    }
}
