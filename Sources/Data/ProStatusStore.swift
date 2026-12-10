import Foundation

/// Remembers the last known Pro state, so Pro shows at once on launch before StoreKit answers.
/// Debug builds also keep a switch that pretends Pro is bought.
@MainActor
final class ProStatusStore {
    private let defaults: UserDefaults
    private let purchasedKey = "renew.proPurchased"
    private let debugKey = "renew.debugPro"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var purchased: Bool {
        get { defaults.bool(forKey: purchasedKey) }
        set { defaults.set(newValue, forKey: purchasedKey) }
    }

    var debugPro: Bool {
        get {
            #if DEBUG
            defaults.bool(forKey: debugKey)
            #else
            false
            #endif
        }
        set { defaults.set(newValue, forKey: debugKey) }
    }

    var isPro: Bool { purchased || debugPro }
}
