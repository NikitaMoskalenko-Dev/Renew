import Foundation

/// Remembers the main currency: the one totals lead with and new subscriptions start in.
@MainActor
final class CurrencySettingsStore {
    private let defaults: UserDefaults
    private let key = "renew.currency"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var currency: String {
        get { defaults.string(forKey: key) ?? Currencies.defaultCode() }
        set { defaults.set(newValue, forKey: key) }
    }
}
