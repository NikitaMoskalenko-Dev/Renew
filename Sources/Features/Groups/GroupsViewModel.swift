import Foundation
import Observation

/// The "Groups" tab: every group with a one-line summary, plus what stays private.
@MainActor
@Observable
final class GroupsViewModel {
    struct Row: Identifiable, Hashable {
        let group: SubscriptionGroup
        let memberCount: Int
        let activeCount: Int
        let monthlyTotal: String
        var id: SubscriptionGroup.ID { group.id }
    }

    private let store: AppStore

    init(store: AppStore) {
        self.store = store
    }

    var rows: [Row] {
        store.groups.map { group in
            let shared = store.subscriptions(in: group)
            return Row(
                group: group,
                memberCount: store.members(in: group).count,
                activeCount: shared.filter { $0.status == .active }.count,
                monthlyTotal: store.monthlyTotalText(shared)
            )
        }
    }

    var hasGroups: Bool { !store.groups.isEmpty }

    var canCreateGroup: Bool { store.canCreateGroup }

    /// Shown on the free plan, so the limit is known before it is hit.
    var showsFreePlanNote: Bool { !store.isPro }

    /// Groups the free plan hides. They come back with Pro.
    var lockedGroupCount: Int { store.lockedGroupCount }

    /// What is not shared with any group.
    var privateSummary: String {
        let active = store.privateSubscriptions.filter { $0.status == .active }
        let total = store.monthlyTotalText(active)
        return "\(String(localized: "\(active.count) subscriptions")) · \(total)"
    }

    @discardableResult
    func createGroup(named name: String) -> SubscriptionGroup? {
        store.createGroup(named: name)
    }

    func makeDetailViewModel(for id: SubscriptionGroup.ID) -> GroupDetailViewModel {
        GroupDetailViewModel(groupID: id, store: store)
    }
}
