import Foundation

/// Everything the app persists. The domain only knows this protocol;
/// `SwiftDataRenewRepository` implements it, tests and previews use the in-memory one.
///
/// Deleting never removes a row: it marks the record as deleted (a tombstone) so the deletion can be
/// sent to other devices. Reads leave tombstones out; `changes(since:)` includes them.
@MainActor
protocol RenewRepository: AnyObject {
    func subscriptions() throws -> [Subscription]
    func members() throws -> [Member]
    func groups() throws -> [SubscriptionGroup]
    func profile() throws -> UserProfile
    /// One-time purchases, newest first.
    func purchases() throws -> [OneTimePurchase]

    /// Inserts a new subscription or replaces the one with the same `id`.
    func upsert(_ subscription: Subscription) throws
    func deleteSubscription(id: Subscription.ID) throws

    func upsert(_ member: Member) throws
    func deleteMember(id: Member.ID) throws

    func upsert(_ group: SubscriptionGroup) throws
    func deleteGroup(id: SubscriptionGroup.ID) throws

    /// Inserts a new purchase or replaces the one with the same `id`.
    func upsert(_ purchase: OneTimePurchase) throws
    func deletePurchase(id: OneTimePurchase.ID) throws

    func save(_ profile: UserProfile) throws

    // MARK: Sync

    /// Every record (tombstones included) written after `date`, oldest first. `nil` returns everything.
    func changes(since date: Date?) throws -> [SyncRecord]

    /// Merges records that came from elsewhere. For each one the newest write wins, so applying the same
    /// records twice, or in any order, gives the same result. Records this app cannot read are skipped.
    func apply(_ records: [SyncRecord]) throws
}
