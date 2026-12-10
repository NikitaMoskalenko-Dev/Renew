import Foundation

/// Repository for tests and previews. Nothing is written to disk. It stores `SyncRecord`s, the same
/// shape the SwiftData rows have, so both implementations merge changes in exactly the same way.
@MainActor
final class InMemoryRenewRepository: RenewRepository {
    private var records: [SyncRecord] = []
    private var storedProfile: UserProfile
    private let now: () -> Date

    init(
        subscriptions: [Subscription] = [],
        members: [Member] = [],
        groups: [SubscriptionGroup] = [],
        purchases: [OneTimePurchase] = [],
        profile: UserProfile = UserProfile(displayName: String(localized: "Me")),
        now: @escaping () -> Date = { .now }
    ) {
        self.storedProfile = profile
        self.now = now
        // Keep the order the caller gave by spacing the creation times one second apart.
        let base = now()
        for (index, group) in groups.enumerated() {
            records.append(SyncRecord(group, createdAt: base.addingTimeInterval(Double(index)), updatedAt: base))
        }
        for (index, member) in members.enumerated() {
            records.append(SyncRecord(member, createdAt: base.addingTimeInterval(Double(index)), updatedAt: base))
        }
        for (index, subscription) in subscriptions.enumerated() {
            records.append(SyncRecord(subscription, createdAt: base.addingTimeInterval(Double(index)), updatedAt: base))
        }
        for (index, purchase) in purchases.enumerated() {
            records.append(SyncRecord(purchase, createdAt: base.addingTimeInterval(Double(index)), updatedAt: base))
        }
    }

    // MARK: Reading

    private func live(_ kind: SyncRecord.Kind) -> [SyncRecord] {
        records.enumerated()
            .filter { $0.element.kind == kind && !$0.element.isDeleted }
            .sorted { ($0.element.createdAt, $0.offset) < ($1.element.createdAt, $1.offset) }
            .map(\.element)
    }

    func subscriptions() throws -> [Subscription] { live(.subscription).compactMap(\.subscriptionValue) }
    func members() throws -> [Member] { live(.member).compactMap(\.memberValue) }
    func groups() throws -> [SubscriptionGroup] { live(.group).compactMap(\.groupValue) }
    func profile() throws -> UserProfile { storedProfile }

    func purchases() throws -> [OneTimePurchase] {
        // Newest date first; on the same date the one added last first, like the SwiftData store.
        live(.purchase).reversed().compactMap(\.purchaseValue).sorted { $0.date > $1.date }
    }

    // MARK: Writing

    private func index(of kind: SyncRecord.Kind, _ id: UUID) -> Int? {
        records.firstIndex { $0.kind == kind && $0.id == id }
    }

    private func store(_ make: (_ createdAt: Date, _ updatedAt: Date) -> SyncRecord, kind: SyncRecord.Kind, id: UUID) {
        let stamp = now()
        if let position = index(of: kind, id) {
            records[position] = make(records[position].createdAt, stamp)
        } else {
            records.append(make(stamp, stamp))
        }
    }

    private func tombstone(_ kind: SyncRecord.Kind, _ id: UUID) {
        guard let position = index(of: kind, id), !records[position].isDeleted else { return }
        let stamp = now()
        records[position].deletedAt = stamp
        records[position].updatedAt = stamp
    }

    func upsert(_ subscription: Subscription) throws {
        store({ SyncRecord(subscription, createdAt: $0, updatedAt: $1) }, kind: .subscription, id: subscription.id)
    }

    func deleteSubscription(id: Subscription.ID) throws { tombstone(.subscription, id) }

    func upsert(_ member: Member) throws {
        store({ SyncRecord(member, createdAt: $0, updatedAt: $1) }, kind: .member, id: member.id)
    }

    func deleteMember(id: Member.ID) throws { tombstone(.member, id) }

    func upsert(_ group: SubscriptionGroup) throws {
        store({ SyncRecord(group, createdAt: $0, updatedAt: $1) }, kind: .group, id: group.id)
    }

    func deleteGroup(id: SubscriptionGroup.ID) throws { tombstone(.group, id) }

    func upsert(_ purchase: OneTimePurchase) throws {
        store({ SyncRecord(purchase, createdAt: $0, updatedAt: $1) }, kind: .purchase, id: purchase.id)
    }

    func deletePurchase(id: OneTimePurchase.ID) throws { tombstone(.purchase, id) }

    func save(_ profile: UserProfile) throws { storedProfile = profile }

    // MARK: Sync

    func changes(since date: Date?) throws -> [SyncRecord] {
        records
            .filter { date == nil || $0.updatedAt > date! }
            .sorted { ($0.updatedAt, $0.id.uuidString) < ($1.updatedAt, $1.id.uuidString) }
    }

    func apply(_ incoming: [SyncRecord]) throws {
        for record in incoming where record.isReadable {
            if let position = index(of: record.kind, record.id) {
                let local = records[position]
                if record.wins(over: (local.updatedAt, local.deletedAt)) { records[position] = record }
            } else {
                records.append(record)
            }
        }
    }
}
