import Foundation

/// What a person may do in a group. Stored on every member so it can be enforced once groups are shared
/// between devices; on one device the owner is the only real user.
enum GroupRole: String, CaseIterable, Sendable {
    case owner, editor, viewer

    var canEditSubscriptions: Bool { self != .viewer }
    var canManageGroup: Bool { self == .owner }

    var title: String {
        switch self {
        case .owner: String(localized: "Owner")
        case .editor: String(localized: "Editor")
        case .viewer: String(localized: "Viewer")
        }
    }

    /// Unknown values (from a newer app version) get the least surprising role.
    init(storage: String) {
        self = GroupRole(rawValue: storage) ?? .editor
    }
}

/// A set of people who see each other's shared subscriptions: a family, a flat, a team.
/// Subscriptions outside any group are private.
struct SubscriptionGroup: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}
