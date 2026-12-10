#if DEBUG
import Foundation

/// Which data the app shows. Debug builds only: release builds always use the real data.
enum DataMode: String, CaseIterable, Identifiable, Sendable {
    case real, mock

    var id: Self { self }

    var title: String {
        switch self {
        case .real: "Real data"
        case .mock: "Mock data"
        }
    }
}

/// Remembers the chosen mode between launches.
@MainActor
final class DataModeStore {
    private let defaults: UserDefaults
    private let key = "renew.dataMode"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var mode: DataMode {
        get { defaults.string(forKey: key).flatMap(DataMode.init(rawValue:)) ?? .real }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }
}
#endif
