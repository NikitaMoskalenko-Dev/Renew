import Foundation

/// Local profile shown at the top of the sidebar. There are no accounts: it only
/// carries the name the user wants to see, and is stored with the other data.
struct UserProfile: Hashable, Sendable {
    var displayName: String

    var initial: String { String(displayName.prefix(1)).uppercased() }
}
