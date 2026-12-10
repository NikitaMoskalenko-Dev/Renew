import Foundation
import Observation

/// One subscription prepared for display in a list row.
struct SubscriptionListItem: Identifiable, Hashable, Sendable {
    let subscription: Subscription
    let nextCharge: Date
    let memberName: String?
    /// The group the subscription is shared with, when the list wants to show it.
    var groupName: String?

    var id: Subscription.ID { subscription.id }
}

/// Observable facade over the repository. Screens read from here; every change is written
/// through to the repository and then re-read, so the repository stays the single source of truth.
@MainActor
@Observable
final class AppStore {
    private(set) var subscriptions: [Subscription] = []
    /// One-time purchases, newest first. Kept apart from subscriptions and their totals.
    private(set) var purchases: [OneTimePurchase] = []
    /// Everything stored, before the plan's limits are applied.
    private var allGroups: [SubscriptionGroup] = []
    private var allMembers: [Member] = []
    private(set) var isPro: Bool
    /// Called after `setPro` so the choice can be remembered.
    var onProChange: ((Bool) -> Void)?
    private(set) var profile = UserProfile(displayName: String(localized: "Me"))
    /// Last storage error, shown to the user and cleared when dismissed.
    var lastError: String?
    /// The main currency: totals lead with it and new subscriptions start in it.
    private(set) var currency: String
    /// Called after `setCurrency` so the choice can be remembered.
    var onCurrencyChange: ((String) -> Void)?

    /// True while the app shows throwaway demo data (debug builds only). Reminders are not scheduled for it.
    private(set) var isMockData = false

    private var repository: any RenewRepository

    init(repository: any RenewRepository, startupError: String? = nil, isPro: Bool = false, currency: String = "USD") {
        self.repository = repository
        self.lastError = startupError
        self.isPro = isPro
        self.currency = currency
        reload()
    }

    /// In-memory store for tests and previews.
    convenience init(
        subscriptions: [Subscription] = [],
        members: [Member] = [],
        groups: [SubscriptionGroup] = [],
        isPro: Bool = true
    ) {
        self.init(
            repository: InMemoryRenewRepository(subscriptions: subscriptions, members: members, groups: groups),
            isPro: isPro
        )
    }

    /// Points the store at another repository (used to switch between real and mock data) and re-reads everything.
    func use(_ repository: any RenewRepository, isMock: Bool) {
        self.repository = repository
        isMockData = isMock
        lastError = nil
        reload()
    }

    // MARK: Plan

    var entitlements: Entitlements { Entitlements(isPro: isPro) }

    /// Set by the app: the debug "pretend Pro" switch is remembered apart from purchases.
    var onDebugProToggle: ((Bool) -> Void)?

    func setDebugPro(_ value: Bool) {
        if let onDebugProToggle { onDebugProToggle(value) } else { setPro(value) }
    }

    func setPro(_ value: Bool) {
        guard value != isPro else { return }
        isPro = value
        onProChange?(value)
    }

    func setCurrency(_ code: String) {
        guard code != currency else { return }
        currency = code
        onCurrencyChange?(code)
    }

    var canAddSubscription: Bool { entitlements.canAddSubscription(existing: subscriptions.count) }

    /// Free slots left on the free plan; nil with Pro.
    var remainingSubscriptionSlots: Int? { entitlements.remainingSubscriptions(existing: subscriptions.count) }

    var canCreateGroup: Bool { entitlements.canCreateGroup(existing: allGroups.count) }

    func canAddPerson(to group: SubscriptionGroup) -> Bool {
        entitlements.canAddPerson(currentCount: members(in: group).count)
    }

    /// The groups the plan lets you use. On the free plan the others are hidden, not deleted.
    var groups: [SubscriptionGroup] { entitlements.usable(allGroups) }

    var lockedGroupCount: Int { allGroups.count - groups.count }

    /// People in usable groups. Members left over from before groups, or whose group is gone, are not shown.
    var members: [Member] {
        let ids = Set(groups.map(\.id))
        return allMembers.filter { $0.groupID.map(ids.contains) ?? false }
    }

    // MARK: Reading

    var activeSubscriptions: [Subscription] {
        subscriptions.filter { $0.status == .active }
    }

    var archivedSubscriptions: [Subscription] {
        subscriptions.filter { $0.status != .active }
    }

    var monthlyTotal: Decimal { SubscriptionStats.monthlyTotal(subscriptions, currency: currency) }
    var yearlyTotal: Decimal { SubscriptionStats.yearlyTotal(subscriptions, currency: currency) }

    /// Monthly spending per currency, the main one first.
    var monthlyTotals: [CurrencyAmount] { SubscriptionStats.monthlyTotals(subscriptions, primary: currency) }

    /// "149.60 $ + 12.00 €" for any set of subscriptions.
    func monthlyTotalText(_ subscriptions: [Subscription], multiplier: Decimal = 1) -> String {
        SubscriptionStats.totalsText(
            SubscriptionStats.monthlyTotals(subscriptions, primary: currency), primary: currency, multiplier: multiplier
        )
    }

    func subscription(id: Subscription.ID) -> Subscription? {
        subscriptions.first { $0.id == id }
    }

    func memberName(for subscription: Subscription) -> String? {
        members.first { $0.id == subscription.memberID }?.name
    }

    // MARK: Groups (reading)

    /// The group a subscription is shared with, or `nil` when it is private (or its group no longer exists).
    func group(for subscription: Subscription) -> SubscriptionGroup? {
        groups.first { $0.id == subscription.groupID }
    }

    func members(in group: SubscriptionGroup) -> [Member] {
        members.filter { $0.groupID == group.id }
    }

    /// Every subscription shared with the group, whatever its status.
    func subscriptions(in group: SubscriptionGroup) -> [Subscription] {
        subscriptions.filter { $0.groupID == group.id }
    }

    /// Subscriptions that belong to nobody but this device's owner.
    var privateSubscriptions: [Subscription] {
        subscriptions.filter { group(for: $0) == nil }
    }

    /// Whether the subscription is part of the owner's own spending: private, or shared but paid by them.
    /// On this device "me" is the owner of the group; once groups sync it will be the signed-in participant.
    func isMine(_ subscription: Subscription) -> Bool {
        guard let group = group(for: subscription) else { return true }
        return subscription.memberID != nil && subscription.memberID == owner(of: group)?.id
    }

    /// The person who created the group; the default payer for what is added to it.
    func owner(of group: SubscriptionGroup) -> Member? {
        let people = members(in: group)
        return people.first { $0.role == .owner } ?? people.first
    }

    func listItem(
        for subscription: Subscription, now: Date, calendar: Calendar, showsGroup: Bool = false
    ) -> SubscriptionListItem {
        SubscriptionListItem(
            subscription: subscription,
            nextCharge: subscription.nextCharge(onOrAfter: now, calendar: calendar),
            memberName: memberName(for: subscription),
            groupName: showsGroup ? group(for: subscription)?.name : nil
        )
    }

    func reload() {
        do {
            subscriptions = try repository.subscriptions()
            allGroups = try repository.groups()
            allMembers = try repository.members()
            profile = try repository.profile()
            purchases = try repository.purchases()
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: Writing

    /// Adds a new subscription or saves changes to an existing one. New ones respect the plan's limit.
    func add(_ subscription: Subscription) {
        let isNew = self.subscription(id: subscription.id) == nil
        guard !isNew || canAddSubscription else {
            lastError = String(localized: "The free plan tracks up to \(Entitlements.freeSubscriptionCount) subscriptions. Pro removes the limit.")
            return
        }
        perform { try repository.upsert(subscription) }
    }

    /// Adds imported rows to a member's group, or as private ones when there is no member.
    func add(_ candidates: [ImportCandidate], member: Member?) {
        add(candidates, group: member.flatMap { member in groups.first { $0.id == member.groupID } }, member: member)
    }

    func add(_ candidates: [ImportCandidate], group: SubscriptionGroup?, member: Member?) {
        let limit = remainingSubscriptionSlots ?? .max
        let new = candidates.prefix(limit).compactMap { candidate -> Subscription? in
            guard let price = candidate.price else { return nil }
            return Subscription(
                name: candidate.name, plan: candidate.plan, price: price,
                currency: candidate.currency, period: candidate.period,
                anchorDate: candidate.nextCharge ?? .now,
                category: candidate.category,
                memberID: group == nil ? nil : member?.id, groupID: group?.id
            )
        }
        perform { for subscription in new { try repository.upsert(subscription) } }
    }

    /// Adds what the share extension saved, as far as the plan allows. Returns how many were left out.
    @discardableResult
    func addPending(_ items: [PendingSubscription]) -> Int {
        let limit = remainingSubscriptionSlots ?? .max
        let accepted = items.prefix(limit).map(\.subscription).filter { subscription(id: $0.id) == nil }
        if !accepted.isEmpty {
            perform { for subscription in accepted { try repository.upsert(subscription) } }
        }
        let skipped = items.count - min(items.count, limit)
        if skipped > 0 {
            lastError = String(localized: "The free plan tracks up to \(Entitlements.freeSubscriptionCount) subscriptions. Pro removes the limit.")
        }
        return skipped
    }

    func setStatus(_ status: SubscriptionStatus, for subscription: Subscription) {
        var updated = subscription
        updated.status = status
        perform { try repository.upsert(updated) }
    }

    func delete(_ subscription: Subscription) {
        perform { try repository.deleteSubscription(id: subscription.id) }
    }

    // MARK: Groups (writing)

    /// Creates a group and its owner, named after the profile. Returns nil for a blank name or when saving failed.
    @discardableResult
    func createGroup(named name: String) -> SubscriptionGroup? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, canCreateGroup else { return nil }
        let group = SubscriptionGroup(name: trimmed)
        let owner = Member(name: profile.displayName, groupID: group.id, role: .owner)
        let saved = perform {
            try repository.upsert(group)
            try repository.upsert(owner)
        }
        return saved ? group : nil
    }

    func renameGroup(_ group: SubscriptionGroup, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var renamed = group
        renamed.name = trimmed
        perform { try repository.upsert(renamed) }
    }

    /// Deleting a group removes its people but keeps their subscriptions: they become private.
    func deleteGroup(_ group: SubscriptionGroup) {
        perform {
            for var subscription in subscriptions(in: group) {
                subscription.groupID = nil
                subscription.memberID = nil
                try repository.upsert(subscription)
            }
            for member in members(in: group) { try repository.deleteMember(id: member.id) }
            try repository.deleteGroup(id: group.id)
        }
    }

    @discardableResult
    func addMember(named name: String, isKid: Bool, to group: SubscriptionGroup) -> Member? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, canAddPerson(to: group) else { return nil }
        let member = Member(name: trimmed, isKid: isKid, groupID: group.id, role: .editor)
        return perform { try repository.upsert(member) } ? member : nil
    }

    func renameMember(_ member: Member, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var renamed = member
        renamed.name = trimmed
        perform { try repository.upsert(renamed) }
    }

    /// The owner stays: a group always has someone who can manage it. What the person paid for stays in the
    /// group, with nobody marked as the payer.
    func removeMember(_ member: Member) {
        guard member.role != .owner else { return }
        perform {
            for var subscription in subscriptions where subscription.memberID == member.id {
                subscription.memberID = nil
                try repository.upsert(subscription)
            }
            try repository.deleteMember(id: member.id)
        }
    }

    /// Shares a subscription with a group (paid by `payer`, by default the group's owner) or makes it private.
    func assign(_ subscription: Subscription, to group: SubscriptionGroup?, payer: Member? = nil) {
        var updated = subscription
        updated.groupID = group?.id
        if let group {
            let valid = payer.flatMap { $0.groupID == group.id ? $0 : nil }
            updated.memberID = (valid ?? owner(of: group))?.id
        } else {
            updated.memberID = nil
        }
        perform { try repository.upsert(updated) }
    }

    func setPayer(_ payer: Member?, for subscription: Subscription) {
        guard let group = group(for: subscription) else { return }
        var updated = subscription
        updated.memberID = payer.flatMap { $0.groupID == group.id ? $0.id : nil }
        perform { try repository.upsert(updated) }
    }

    // MARK: One-time purchases

    /// "12.99 $ + 3.00 €" spent on purchases dated this month (or this year, with `.year`).
    func purchaseTotalText(in component: Calendar.Component, now: Date = .now, calendar: Calendar = .current) -> String {
        SubscriptionStats.totalsText(
            PurchaseStats.totals(purchases, in: component, of: now, primary: currency, calendar: calendar), primary: currency
        )
    }

    func purchase(id: OneTimePurchase.ID) -> OneTimePurchase? {
        purchases.first { $0.id == id }
    }

    /// Adds a purchase or saves changes to an existing one. Purchases have no free-plan limit.
    @discardableResult
    func save(_ purchase: OneTimePurchase) -> Bool {
        perform { try repository.upsert(purchase) }
    }

    func delete(_ purchase: OneTimePurchase) {
        perform { try repository.deletePurchase(id: purchase.id) }
    }

    func rename(to displayName: String) {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        perform { try repository.save(UserProfile(displayName: trimmed)) }
    }

    /// Writes, then re-reads. If the write fails nothing changes and the error is surfaced.
    @discardableResult
    private func perform(_ work: () throws -> Void) -> Bool {
        do {
            try work()
            reload()
            return true
        } catch {
            lastError = error.localizedDescription
            reload()
            return false
        }
    }
}
