import Foundation

/// What the current plan allows. Free: up to five subscriptions and one group of up to two people.
/// Pro: no limits. Nothing is ever deleted when the plan drops back to free: what is over the limit is
/// hidden and comes back with Pro.
struct Entitlements: Equatable, Sendable {
    static let freeGroupCount = 1
    static let freeGroupSize = 2
    static let freeSubscriptionCount = 5

    var isPro: Bool

    var maxSubscriptions: Int? { isPro ? nil : Self.freeSubscriptionCount }
    var maxGroups: Int? { isPro ? nil : Self.freeGroupCount }
    var maxPeoplePerGroup: Int? { isPro ? nil : Self.freeGroupSize }

    /// `existing` counts every group, including the ones hidden by the free plan.
    func canCreateGroup(existing: Int) -> Bool {
        maxGroups.map { existing < $0 } ?? true
    }

    /// `existing` counts every stored subscription, archived ones included.
    func canAddSubscription(existing: Int) -> Bool {
        maxSubscriptions.map { existing < $0 } ?? true
    }

    /// How many more subscriptions fit; nil means no limit.
    func remainingSubscriptions(existing: Int) -> Int? {
        maxSubscriptions.map { max(0, $0 - existing) }
    }

    func canAddPerson(currentCount: Int) -> Bool {
        maxPeoplePerGroup.map { currentCount < $0 } ?? true
    }

    /// The groups the plan lets you use: on the free plan the oldest ones, up to the limit.
    func usable(_ groups: [SubscriptionGroup]) -> [SubscriptionGroup] {
        maxGroups.map { Array(groups.prefix($0)) } ?? groups
    }
}
