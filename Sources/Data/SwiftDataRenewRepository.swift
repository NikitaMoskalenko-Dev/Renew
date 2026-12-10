import Foundation
import SwiftData

@MainActor
final class SwiftDataRenewRepository: RenewRepository {
    private let context: ModelContext
    private let now: () -> Date
    /// Contexts do not retain their container; tests that build a container just for this repository pass it here.
    private let container: ModelContainer?

    init(context: ModelContext, now: @escaping () -> Date = { .now }, keeping container: ModelContainer? = nil) {
        self.context = context
        self.now = now
        self.container = container
    }

    convenience init(container: ModelContainer, now: @escaping () -> Date = { .now }) {
        self.init(context: container.mainContext, now: now)
    }

    // MARK: Reading (tombstones are left out)

    func subscriptions() throws -> [Subscription] {
        let descriptor = FetchDescriptor<SubscriptionRecord>(
            predicate: #Predicate { $0.deletedAt == nil }, sortBy: [SortDescriptor(\.createdAt)]
        )
        return try context.fetch(descriptor).map(\.domain)
    }

    func members() throws -> [Member] {
        let descriptor = FetchDescriptor<MemberRecord>(
            predicate: #Predicate { $0.deletedAt == nil }, sortBy: [SortDescriptor(\.createdAt)]
        )
        return try context.fetch(descriptor).map(\.domain)
    }

    func groups() throws -> [SubscriptionGroup] {
        let descriptor = FetchDescriptor<GroupRecord>(
            predicate: #Predicate { $0.deletedAt == nil }, sortBy: [SortDescriptor(\.createdAt)]
        )
        return try context.fetch(descriptor).map(\.domain)
    }

    func purchases() throws -> [OneTimePurchase] {
        let descriptor = FetchDescriptor<PurchaseRecord>(
            predicate: #Predicate { $0.deletedAt == nil },
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.createdAt, order: .reverse)]
        )
        return try context.fetch(descriptor).map(\.domain)
    }

    func profile() throws -> UserProfile {
        let record = try context.fetch(FetchDescriptor<ProfileRecord>()).first
        return UserProfile(displayName: record?.displayName ?? String(localized: "Me"))
    }

    // MARK: Writing

    func upsert(_ subscription: Subscription) throws {
        let existing = try subscriptionRecord(subscription.id)
        let stamp = now()
        let record = SyncRecord(subscription, createdAt: existing?.createdAt ?? stamp, updatedAt: stamp)
        try write(record, over: existing)
    }

    func deleteSubscription(id: Subscription.ID) throws {
        guard let existing = try subscriptionRecord(id), existing.deletedAt == nil else { return }
        let stamp = now()
        existing.deletedAt = stamp
        existing.updatedAt = stamp
        try context.save()
    }

    func upsert(_ member: Member) throws {
        let existing = try memberRecord(member.id)
        let stamp = now()
        let record = SyncRecord(member, createdAt: existing?.createdAt ?? stamp, updatedAt: stamp)
        try write(record, over: existing)
    }

    func deleteMember(id: Member.ID) throws {
        guard let existing = try memberRecord(id), existing.deletedAt == nil else { return }
        let stamp = now()
        existing.deletedAt = stamp
        existing.updatedAt = stamp
        try context.save()
    }

    func upsert(_ group: SubscriptionGroup) throws {
        let existing = try groupRecord(group.id)
        let stamp = now()
        let record = SyncRecord(group, createdAt: existing?.createdAt ?? stamp, updatedAt: stamp)
        try write(record, over: existing)
    }

    func deleteGroup(id: SubscriptionGroup.ID) throws {
        guard let existing = try groupRecord(id), existing.deletedAt == nil else { return }
        let stamp = now()
        existing.deletedAt = stamp
        existing.updatedAt = stamp
        try context.save()
    }

    func upsert(_ purchase: OneTimePurchase) throws {
        let existing = try purchaseRecord(purchase.id)
        let stamp = now()
        let record = SyncRecord(purchase, createdAt: existing?.createdAt ?? stamp, updatedAt: stamp)
        try write(record, over: existing)
    }

    func deletePurchase(id: OneTimePurchase.ID) throws {
        guard let existing = try purchaseRecord(id), existing.deletedAt == nil else { return }
        let stamp = now()
        existing.deletedAt = stamp
        existing.updatedAt = stamp
        try context.save()
    }

    func save(_ profile: UserProfile) throws {
        if let existing = try context.fetch(FetchDescriptor<ProfileRecord>()).first {
            existing.displayName = profile.displayName
        } else {
            let record = ProfileRecord()
            record.displayName = profile.displayName
            context.insert(record)
        }
        try context.save()
    }

    // MARK: Sync

    func changes(since date: Date?) throws -> [SyncRecord] {
        var all = try context.fetch(FetchDescriptor<GroupRecord>()).map(\.syncRecord)
        all += try context.fetch(FetchDescriptor<MemberRecord>()).map(\.syncRecord)
        all += try context.fetch(FetchDescriptor<SubscriptionRecord>()).map(\.syncRecord)
        all += try context.fetch(FetchDescriptor<PurchaseRecord>()).map(\.syncRecord)
        return all
            .filter { date == nil || $0.updatedAt > date! }
            .sorted { ($0.updatedAt, $0.id.uuidString) < ($1.updatedAt, $1.id.uuidString) }
    }

    func apply(_ records: [SyncRecord]) throws {
        for record in records where record.isReadable {
            switch record.kind {
            case .group:
                let existing = try groupRecord(record.id)
                if existing == nil || record.wins(over: (existing!.updatedAt, existing!.deletedAt)) {
                    try write(record, over: existing, save: false)
                }
            case .member:
                let existing = try memberRecord(record.id)
                if existing == nil || record.wins(over: (existing!.updatedAt, existing!.deletedAt)) {
                    try write(record, over: existing, save: false)
                }
            case .subscription:
                let existing = try subscriptionRecord(record.id)
                if existing == nil || record.wins(over: (existing!.updatedAt, existing!.deletedAt)) {
                    try write(record, over: existing, save: false)
                }
            case .purchase:
                let existing = try purchaseRecord(record.id)
                if existing == nil || record.wins(over: (existing!.updatedAt, existing!.deletedAt)) {
                    try write(record, over: existing, save: false)
                }
            }
        }
        try context.save()
    }

    // MARK: Helpers

    private func subscriptionRecord(_ id: UUID) throws -> SubscriptionRecord? {
        try context.fetch(FetchDescriptor<SubscriptionRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func memberRecord(_ id: UUID) throws -> MemberRecord? {
        try context.fetch(FetchDescriptor<MemberRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func groupRecord(_ id: UUID) throws -> GroupRecord? {
        try context.fetch(FetchDescriptor<GroupRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func purchaseRecord(_ id: UUID) throws -> PurchaseRecord? {
        try context.fetch(FetchDescriptor<PurchaseRecord>(predicate: #Predicate { $0.id == id })).first
    }

    private func write(_ record: SyncRecord, over existing: PurchaseRecord?, save: Bool = true) throws {
        let row = existing ?? PurchaseRecord()
        row.write(record)
        if existing == nil { context.insert(row) }
        if save { try context.save() }
    }

    private func write(_ record: SyncRecord, over existing: SubscriptionRecord?, save: Bool = true) throws {
        let row = existing ?? SubscriptionRecord()
        row.write(record)
        if existing == nil { context.insert(row) }
        if save { try context.save() }
    }

    private func write(_ record: SyncRecord, over existing: MemberRecord?, save: Bool = true) throws {
        let row = existing ?? MemberRecord()
        row.write(record)
        if existing == nil { context.insert(row) }
        if save { try context.save() }
    }

    private func write(_ record: SyncRecord, over existing: GroupRecord?, save: Bool = true) throws {
        let row = existing ?? GroupRecord()
        row.write(record)
        if existing == nil { context.insert(row) }
        if save { try context.save() }
    }
}
