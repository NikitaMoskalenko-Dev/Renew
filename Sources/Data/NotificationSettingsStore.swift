import Foundation

/// Keeps reminder settings in `UserDefaults`. They are per device, so they do not go into the
/// subscription database (and later will not sync through iCloud).
@MainActor
final class NotificationSettingsStore {
    private let defaults: UserDefaults
    private let key = "renew.notificationSettings"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> NotificationSettings {
        guard
            let data = defaults.data(forKey: key),
            let settings = try? JSONDecoder().decode(NotificationSettings.self, from: data)
        else { return NotificationSettings() }
        return settings
    }

    func save(_ settings: NotificationSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}
