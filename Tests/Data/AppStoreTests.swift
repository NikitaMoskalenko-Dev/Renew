import Foundation
import Testing
@testable import Renew

private struct Boom: LocalizedError {
    var errorDescription: String? { "disk is full" }
}

/// Repository that reads fine but fails every write.
@MainActor
private final class FailingRepository: RenewRepository {
    let seed: [Subscription]
    init(seed: [Subscription] = []) { self.seed = seed }

    func subscriptions() throws -> [Subscription] { seed }
    func members() throws -> [Member] { [] }
    func groups() throws -> [SubscriptionGroup] { [] }
    func profile() throws -> UserProfile { UserProfile(displayName: "Me") }
    func purchases() throws -> [OneTimePurchase] { [] }
    func upsert(_ purchase: OneTimePurchase) throws { throw Boom() }
    func deletePurchase(id: OneTimePurchase.ID) throws { throw Boom() }
    func upsert(_ subscription: Subscription) throws { throw Boom() }
    func deleteSubscription(id: Subscription.ID) throws { throw Boom() }
    func upsert(_ member: Member) throws { throw Boom() }
    func deleteMember(id: Member.ID) throws { throw Boom() }
    func upsert(_ group: SubscriptionGroup) throws { throw Boom() }
    func deleteGroup(id: SubscriptionGroup.ID) throws { throw Boom() }
    func save(_ profile: UserProfile) throws { throw Boom() }
    func changes(since date: Date?) throws -> [SyncRecord] { [] }
    func apply(_ records: [SyncRecord]) throws { throw Boom() }
}

@MainActor
@Suite("App store write-through")
struct AppStoreTests {
    private let now = day(2025, 5, 10)

    @Test func addingCandidatesWritesOnlyThoseWithAPrice() {
        let store = AppStore(subscriptions: [], members: [])
        let priced = ImportCandidate(name: "Priced", plan: "", price: 5, nextCharge: day(2025, 6, 1), category: .music)
        let unreadable = ImportCandidate(name: "No price", plan: "", price: nil, nextCharge: nil, category: .music)

        store.add([priced, unreadable], member: nil)

        #expect(store.subscriptions.map(\.name) == ["Priced"])
    }

    @Test func settingStatusMovesASubscriptionToTheArchive() {
        let netflix = makeSubscription("Netflix", in: 3, from: now)
        let store = AppStore(subscriptions: [netflix], members: [])
        #expect(store.activeSubscriptions.count == 1)

        store.setStatus(.cancelled, for: netflix)

        #expect(store.activeSubscriptions.isEmpty)
        #expect(store.archivedSubscriptions.map(\.name) == ["Netflix"])
    }

    @Test func deleteRemovesTheSubscription() {
        let netflix = makeSubscription("Netflix", in: 3, from: now)
        let store = AppStore(subscriptions: [netflix], members: [])

        store.delete(netflix)

        #expect(store.subscriptions.isEmpty)
    }

    @Test func renameTrimsAndIgnoresBlankNames() {
        let store = AppStore(subscriptions: [], members: [])

        store.rename(to: "  Sam  ")
        #expect(store.profile.displayName == "Sam")

        store.rename(to: "   ")
        #expect(store.profile.displayName == "Sam")
    }

    @Test func aFailedWriteKeepsTheOldStateAndReportsTheError() {
        let existing = makeSubscription("Existing", in: 1, from: now)
        let store = AppStore(repository: FailingRepository(seed: [existing]))
        #expect(store.lastError == nil)

        store.add(makeSubscription("New", in: 2, from: now))

        #expect(store.subscriptions.map(\.name) == ["Existing"])
        #expect(store.lastError == "disk is full")
    }

    @Test func startupErrorIsSurfaced() {
        let store = AppStore(repository: InMemoryRenewRepository(), startupError: "could not open")
        #expect(store.lastError == "could not open")
    }
}
