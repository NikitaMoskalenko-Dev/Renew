import Foundation
import Observation

/// One group: its people, what they pay, and the subscriptions shared with it.
@MainActor
@Observable
final class GroupDetailViewModel {
    struct MemberRow: Identifiable, Hashable {
        let member: Member
        let activeCount: Int
        let monthlyTotal: String
        var id: Member.ID { member.id }
    }

    let groupID: SubscriptionGroup.ID
    /// The subscription whose details sheet is open.
    var selected: SubscriptionListItem?

    private let store: AppStore
    private let nowProvider: @MainActor () -> Date
    private let calendar: Calendar

    init(
        groupID: SubscriptionGroup.ID,
        store: AppStore,
        now: @escaping @MainActor () -> Date = { Date.now },
        calendar: Calendar = .current
    ) {
        self.groupID = groupID
        self.store = store
        self.nowProvider = now
        self.calendar = calendar
    }

    var now: Date { nowProvider() }

    /// Always the latest version, `nil` once the group has been deleted.
    var group: SubscriptionGroup? { store.groups.first { $0.id == groupID } }
    var isGone: Bool { group == nil }

    var title: String { group?.name ?? "" }

    private var shared: [Subscription] {
        group.map { store.subscriptions(in: $0) } ?? []
    }

    var summary: String {
        let active = shared.filter { $0.status == .active }
        let total = String(localized: "\(store.monthlyTotalText(active)) per month")
        return "\(total) · \(String(localized: "\(active.count) subscriptions"))"
    }

    var memberRows: [MemberRow] {
        guard let group else { return [] }
        return store.members(in: group).map { member in
            let owned = shared.filter { $0.memberID == member.id }
            return MemberRow(
                member: member,
                activeCount: owned.filter { $0.status == .active }.count,
                monthlyTotal: store.monthlyTotalText(owned)
            )
        }
    }

    /// Active subscriptions of the group, soonest charge first.
    var items: [SubscriptionListItem] {
        let now = self.now
        return shared
            .filter { $0.status == .active }
            .map { store.listItem(for: $0, now: now, calendar: calendar) }
            .sorted { $0.nextCharge < $1.nextCharge }
    }

    var canAddPerson: Bool { group.map { store.canAddPerson(to: $0) } ?? false }

    /// The owner always stays, so a group is never left without someone who manages it.
    func canRemove(_ member: Member) -> Bool { member.role != .owner }

    // MARK: Changes

    func rename(to name: String) {
        guard let group else { return }
        store.renameGroup(group, to: name)
    }

    func delete() {
        guard let group else { return }
        store.deleteGroup(group)
    }

    @discardableResult
    func addMember(named name: String, isKid: Bool) -> Member? {
        guard let group else { return nil }
        return store.addMember(named: name, isKid: isKid, to: group)
    }

    func rename(_ member: Member, to name: String) {
        store.renameMember(member, to: name)
    }

    func remove(_ member: Member) {
        guard canRemove(member) else { return }
        store.removeMember(member)
    }

    func open(_ item: SubscriptionListItem) { selected = item }

    func makeDetailViewModel(for item: SubscriptionListItem) -> SubscriptionDetailViewModel {
        SubscriptionDetailViewModel(
            subscriptionID: item.subscription.id, store: store, now: nowProvider, calendar: calendar
        )
    }
}
