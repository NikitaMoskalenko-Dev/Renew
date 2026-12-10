import Foundation
import SwiftData
import Testing
@testable import Renew

/// A clock that moves one second on every call, so "newer" is always well defined.
@MainActor
final class Ticker {
    private var count = 0
    func tick() -> Date {
        count += 1
        return Date(timeIntervalSince1970: 1_700_000_000 + Double(count))
    }
}

@MainActor
private func makeSwiftData(_ ticker: Ticker) throws -> any RenewRepository {
    let container = try RenewPersistence.makeContainer(inMemory: true)
    // The container must outlive the repository; hand both to a holder tied to the repository's life.
    return SwiftDataRenewRepository(context: ModelContext(container), now: ticker.tick, keeping: container)
}

/// Pairs of repositories that stand for two devices: in memory, SwiftData, and one of each.
@MainActor
private func makePair(_ index: Int, _ ticker: Ticker) throws -> (any RenewRepository, any RenewRepository) {
    switch index {
    case 0: (InMemoryRenewRepository(now: ticker.tick), InMemoryRenewRepository(now: ticker.tick))
    case 1: (try makeSwiftData(ticker), try makeSwiftData(ticker))
    default: (try makeSwiftData(ticker), InMemoryRenewRepository(now: ticker.tick))
    }
}

@MainActor
@Suite("Tombstones")
struct TombstoneTests {
    @Test(arguments: [0, 1])
    func deletingHidesTheRowButKeepsATombstone(which: Int) throws {
        let ticker = Ticker()
        let repo: any RenewRepository = which == 0 ? InMemoryRenewRepository(now: ticker.tick) : try makeSwiftData(ticker)
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: day(2025, 1, 1))
        let group = SubscriptionGroup(name: "Family")
        let member = Member(name: "Anna", groupID: group.id)
        try repo.upsert(group); try repo.upsert(member); try repo.upsert(sub)

        try repo.deleteSubscription(id: sub.id)
        try repo.deleteMember(id: member.id)
        try repo.deleteGroup(id: group.id)

        #expect(try repo.subscriptions().isEmpty)
        #expect(try repo.members().isEmpty)
        #expect(try repo.groups().isEmpty)
        let records = try repo.changes(since: nil)
        #expect(records.count == 3)
        #expect(records.allSatisfy { $0.deletedAt != nil })
    }

    @Test(arguments: [0, 1])
    func writingAgainBringsADeletedRowBack(which: Int) throws {
        let ticker = Ticker()
        let repo: any RenewRepository = which == 0 ? InMemoryRenewRepository(now: ticker.tick) : try makeSwiftData(ticker)
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: day(2025, 1, 1))
        try repo.upsert(sub)
        try repo.deleteSubscription(id: sub.id)

        try repo.upsert(sub)

        #expect(try repo.subscriptions() == [sub])
        #expect(try repo.changes(since: nil).first?.deletedAt == nil)
    }

    @Test(arguments: [0, 1])
    func deletingTwiceOrAnUnknownIdChangesNothing(which: Int) throws {
        let ticker = Ticker()
        let repo: any RenewRepository = which == 0 ? InMemoryRenewRepository(now: ticker.tick) : try makeSwiftData(ticker)
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: day(2025, 1, 1))
        try repo.upsert(sub)
        try repo.deleteSubscription(id: sub.id)
        let before = try repo.changes(since: nil)

        try repo.deleteSubscription(id: sub.id)
        try repo.deleteSubscription(id: UUID())

        #expect(try repo.changes(since: nil) == before)
    }

    @Test(arguments: [0, 1])
    func groupsAreStoredAndRenamed(which: Int) throws {
        let ticker = Ticker()
        let repo: any RenewRepository = which == 0 ? InMemoryRenewRepository(now: ticker.tick) : try makeSwiftData(ticker)
        var group = SubscriptionGroup(name: "Family")
        try repo.upsert(group)
        #expect(try repo.groups() == [group])

        group.name = "Home"
        try repo.upsert(group)

        #expect(try repo.groups() == [group])
    }

    @Test(arguments: [0, 1])
    func membersKeepTheirGroupAndRole(which: Int) throws {
        let ticker = Ticker()
        let repo: any RenewRepository = which == 0 ? InMemoryRenewRepository(now: ticker.tick) : try makeSwiftData(ticker)
        let group = SubscriptionGroup(name: "Family")
        let owner = Member(name: "Sam", groupID: group.id, role: .owner)
        let kid = Member(name: "Mia", isKid: true, groupID: group.id, role: .viewer)
        try repo.upsert(group); try repo.upsert(owner); try repo.upsert(kid)

        #expect(try repo.members() == [owner, kid])
    }
}

@MainActor
@Suite("Sync records")
struct SyncRecordTests {
    @Test func changesCanBeFilteredByTime() throws {
        let ticker = Ticker()
        let repo = InMemoryRenewRepository(now: ticker.tick)
        let first = Subscription(name: "A", price: 1, anchorDate: day(2025, 1, 1))
        let second = Subscription(name: "B", price: 2, anchorDate: day(2025, 1, 1))
        try repo.upsert(first)
        let cut = try #require(try repo.changes(since: nil).first?.updatedAt)
        try repo.upsert(second)

        let newer = try repo.changes(since: cut)

        #expect(newer.map(\.id) == [second.id])
    }

    @Test func recordsSurviveJSON() throws {
        let sub = Subscription(
            name: "Netflix", plan: "Premium", price: Decimal(string: "22.99")!, currency: "EUR",
            period: .everyDays(73), anchorDate: day(2025, 3, 14), category: .video,
            memberID: UUID(), groupID: UUID(), status: .paused
        )
        let member = Member(name: "Anna", isKid: true, groupID: UUID(), role: .viewer)
        let group = SubscriptionGroup(name: "Family")
        let records = [
            SyncRecord(sub, createdAt: day(2025, 1, 1), updatedAt: day(2025, 2, 1)),
            SyncRecord(member, createdAt: day(2025, 1, 1), updatedAt: day(2025, 2, 1), deletedAt: day(2025, 3, 1)),
            SyncRecord(group, createdAt: day(2025, 1, 1), updatedAt: day(2025, 2, 1)),
        ]

        let data = try JSONEncoder().encode(records)
        let restored = try JSONDecoder().decode([SyncRecord].self, from: data)

        #expect(restored == records)
        #expect(restored[0].subscriptionValue == sub)
        #expect(restored[1].memberValue == member)
        #expect(restored[1].isDeleted)
        #expect(restored[2].groupValue == group)
    }

    @Test func moneyTravelsAsExactText() {
        let sub = Subscription(name: "X", price: Decimal(string: "123456789.87")!, anchorDate: day(2025, 1, 1))
        let record = SyncRecord(sub, createdAt: day(2025, 1, 1), updatedAt: day(2025, 1, 1))
        #expect(record.subscription?.priceText == "123456789.87")
    }

    @Test func aNewerVersionOrAMissingPayloadIsNotReadable() {
        var future = SyncRecord(SubscriptionGroup(name: "G"), createdAt: day(2025, 1, 1), updatedAt: day(2025, 1, 1))
        future.version = SyncRecord.currentVersion + 1
        #expect(!future.isReadable)

        var empty = SyncRecord(SubscriptionGroup(name: "G"), createdAt: day(2025, 1, 1), updatedAt: day(2025, 1, 1))
        empty.group = nil
        #expect(!empty.isReadable)
    }

    @Test func unknownValuesFallBackInsteadOfFailing() {
        var record = SyncRecord(
            Subscription(name: "X", price: 1, anchorDate: day(2025, 1, 1)),
            createdAt: day(2025, 1, 1), updatedAt: day(2025, 1, 1)
        )
        record.subscription?.category = "teleportation"
        record.subscription?.status = "dormant"
        record.subscription?.periodKind = "fortnightly"

        let value = record.subscriptionValue
        #expect(value?.category == .other)
        #expect(value?.status == .active)
        #expect(value?.period == .monthly)
    }

    @Test func theNewestWriteWinsAndADeletionBreaksTies() {
        let sub = SyncRecord(Subscription(name: "X", price: 1, anchorDate: day(2025, 1, 1)), createdAt: day(2025, 1, 1), updatedAt: day(2025, 2, 1))
        #expect(sub.wins(over: (day(2025, 1, 15), nil)))
        #expect(!sub.wins(over: (day(2025, 2, 15), nil)))
        #expect(!sub.wins(over: (day(2025, 2, 1), nil)))

        var deletion = sub
        deletion.deletedAt = day(2025, 2, 1)
        #expect(deletion.wins(over: (day(2025, 2, 1), nil)))
        #expect(!sub.wins(over: (day(2025, 2, 1), day(2025, 2, 1))))
    }

    @Test func localOnlyTransportDoesNothing() async throws {
        let transport = LocalOnlyTransport()
        try await transport.push([SyncRecord(SubscriptionGroup(name: "G"), createdAt: .now, updatedAt: .now)])
        let pull = try await transport.pull(after: .start)
        #expect(pull.records.isEmpty)
        #expect(pull.cursor == .start)
    }
}

@MainActor
@Suite("Merging between two devices")
struct MergeTests {
    private func sync(_ from: any RenewRepository, to target: any RenewRepository) throws {
        try target.apply(try from.changes(since: nil))
    }

    @Test(arguments: [0, 1, 2])
    func aNewDeviceReceivesEverything(index: Int) throws {
        let ticker = Ticker()
        let (a, b) = try makePair(index, ticker)
        let group = SubscriptionGroup(name: "Family")
        let anna = Member(name: "Anna", groupID: group.id)
        let sub = Subscription(name: "Netflix", price: Decimal(string: "22.99")!, anchorDate: day(2025, 1, 1), memberID: anna.id, groupID: group.id)
        try a.upsert(group); try a.upsert(anna); try a.upsert(sub)

        try sync(a, to: b)

        #expect(try b.groups() == [group])
        #expect(try b.members() == [anna])
        #expect(try b.subscriptions() == [sub])
    }

    @Test(arguments: [0, 1, 2])
    func theNewerEditWinsInBothDirections(index: Int) throws {
        let ticker = Ticker()
        let (a, b) = try makePair(index, ticker)
        var sub = Subscription(name: "Netflix", price: 10, anchorDate: day(2025, 1, 1))
        try a.upsert(sub)
        try sync(a, to: b)

        sub.name = "Edited on A"
        try a.upsert(sub)
        sub.name = "Edited on B"
        try b.upsert(sub)   // later, so it should win everywhere
        try sync(a, to: b)
        try sync(b, to: a)

        #expect(try a.subscriptions().map(\.name) == ["Edited on B"])
        #expect(try b.subscriptions().map(\.name) == ["Edited on B"])
    }

    @Test(arguments: [0, 1, 2])
    func aDeletionTravels(index: Int) throws {
        let ticker = Ticker()
        let (a, b) = try makePair(index, ticker)
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: day(2025, 1, 1))
        try a.upsert(sub)
        try sync(a, to: b)

        try b.deleteSubscription(id: sub.id)
        try sync(b, to: a)

        #expect(try a.subscriptions().isEmpty)
    }

    @Test(arguments: [0, 1, 2])
    func aStaleEditDoesNotBringBackADeletedRow(index: Int) throws {
        let ticker = Ticker()
        let (a, b) = try makePair(index, ticker)
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: day(2025, 1, 1))
        try a.upsert(sub)
        let stale = try a.changes(since: nil)
        try sync(a, to: b)
        try b.deleteSubscription(id: sub.id)

        try b.apply(stale)   // the old copy arrives after the deletion

        #expect(try b.subscriptions().isEmpty)
    }

    @Test(arguments: [0, 1, 2])
    func applyingTwiceOrBackwardsGivesTheSameResult(index: Int) throws {
        let ticker = Ticker()
        let (a, b) = try makePair(index, ticker)
        let (_, c) = try makePair(index, ticker)
        var sub = Subscription(name: "One", price: 10, anchorDate: day(2025, 1, 1))
        try a.upsert(sub)
        sub.name = "Two"
        try a.upsert(sub)
        let other = Subscription(name: "Other", price: 5, anchorDate: day(2025, 1, 1))
        try a.upsert(other)
        try a.deleteSubscription(id: other.id)
        let records = try a.changes(since: nil)

        try b.apply(records)
        try b.apply(records)
        try c.apply(records.reversed())

        #expect(try b.subscriptions() == (try c.subscriptions()))
        #expect(try b.subscriptions().map(\.name) == ["Two"])
        #expect(try b.changes(since: nil) == (try c.changes(since: nil)))
    }

    @Test(arguments: [0, 1, 2])
    func recordsTheAppCannotReadAreSkipped(index: Int) throws {
        let ticker = Ticker()
        let (_, b) = try makePair(index, ticker)
        var future = SyncRecord(Subscription(name: "From the future", price: 1, anchorDate: day(2025, 1, 1)), createdAt: day(2025, 1, 1), updatedAt: day(2025, 1, 1))
        future.version = SyncRecord.currentVersion + 1
        var hollow = SyncRecord(SubscriptionGroup(name: "Hollow"), createdAt: day(2025, 1, 1), updatedAt: day(2025, 1, 1))
        hollow.group = nil

        try b.apply([future, hollow])

        #expect(try b.subscriptions().isEmpty)
        #expect(try b.groups().isEmpty)
        #expect(try b.changes(since: nil).isEmpty)
    }

    @Test(arguments: [0, 1, 2])
    func tiesAreResolvedTheSameOnEveryDevice(index: Int) throws {
        let ticker = Ticker()
        let (a, b) = try makePair(index, ticker)
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: day(2025, 1, 1))
        let stamp = day(2025, 3, 1)
        let edit = SyncRecord(sub, createdAt: stamp, updatedAt: stamp)
        var deletion = edit
        deletion.deletedAt = stamp

        try a.apply([edit, deletion])
        try b.apply([deletion, edit])

        #expect(try a.subscriptions().isEmpty)
        #expect(try b.subscriptions().isEmpty)
    }
}

@MainActor
@Suite("Storage migration")
struct MigrationTests {
    @Test func aVersionOneStoreOpensAsTheCurrentVersionWithItsDataIntact() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("renew-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("renew.store")
        let created = Date(timeIntervalSince1970: 1_700_000_000)
        let memberID = UUID()
        let subID = UUID()

        do {
            let schema = Schema(versionedSchema: RenewSchemaV1.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let sub = RenewSchemaV1.SubscriptionRecord()
            sub.id = subID
            sub.name = "Netflix"
            sub.priceText = "22.99"
            sub.memberID = memberID
            sub.createdAt = created
            let member = RenewSchemaV1.MemberRecord()
            member.id = memberID
            member.name = "Anna"
            member.createdAt = created
            container.mainContext.insert(sub)
            container.mainContext.insert(member)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: RenewSchemaV4.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: RenewMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
        let repository = SwiftDataRenewRepository(context: container.mainContext)

        let subscriptions = try repository.subscriptions()
        #expect(subscriptions.map(\.name) == ["Netflix"])
        #expect(subscriptions.first?.price == Decimal(string: "22.99", locale: Locale(identifier: "en_US_POSIX")))
        #expect(subscriptions.first?.memberID == memberID)
        #expect(subscriptions.first?.groupID == nil)
        #expect(try repository.members().map(\.name) == ["Anna"])
        #expect(try repository.members().first?.role == .editor)
        #expect(try repository.groups().isEmpty)

        // Rows written before updatedAt existed carry their creation time, not 1970.
        let records = try repository.changes(since: nil)
        #expect(records.allSatisfy { $0.updatedAt == created })
    }

    @Test func aVersionTwoStoreGetsTheNewSubscriptionFieldsEmpty() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("renew-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("renew.store")

        do {
            let schema = Schema(versionedSchema: RenewSchemaV2.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let sub = RenewSchemaV2.SubscriptionRecord()
            sub.name = "Spotify"
            sub.priceText = "11.99"
            sub.currency = "EUR"
            container.mainContext.insert(sub)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: RenewSchemaV4.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: RenewMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
        let subscription = try #require(try SwiftDataRenewRepository(context: container.mainContext).subscriptions().first)
        #expect(subscription.name == "Spotify")
        #expect(subscription.currency == "EUR")
        #expect(subscription.trialEndDate == nil)
        #expect(subscription.note.isEmpty)
        #expect(subscription.manageURL.isEmpty)
        #expect(subscription.catalogID == nil)
    }

    @Test func aVersionThreeStoreKeepsItsSubscriptionsAndHasNoPurchases() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("renew-migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("renew.store")

        do {
            let schema = Schema(versionedSchema: RenewSchemaV3.self)
            let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
            let sub = RenewSchemaV3.SubscriptionRecord()
            sub.name = "Spotify"
            sub.priceText = "11.99"
            container.mainContext.insert(sub)
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: RenewSchemaV4.self)
        let container = try ModelContainer(
            for: schema, migrationPlan: RenewMigrationPlan.self,
            configurations: ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
        )
        let repository = SwiftDataRenewRepository(context: container.mainContext)
        #expect(try repository.subscriptions().map(\.name) == ["Spotify"])
        #expect(try repository.purchases().isEmpty)
    }

    @Test func newFieldsSurviveAStoreRoundTrip() throws {
        let container = try RenewPersistence.makeContainer(inMemory: true)
        let repository = SwiftDataRenewRepository(context: container.mainContext, keeping: container)
        let original = Subscription(
            name: "Strava", price: 11.99, anchorDate: day(2025, 6, 1), category: .fitness,
            trialEndDate: day(2025, 6, 1), note: "Family plan", manageURL: "strava.com/account", catalogID: "strava"
        )
        try repository.upsert(original)
        #expect(try repository.subscriptions() == [original])
    }

    @Test func recordsFromOlderBuildsWithoutTheNewFieldsStillDecode() throws {
        let json = """
        {"version":1,"kind":"subscription","id":"\(UUID().uuidString)","createdAt":0,"updatedAt":0,
         "subscription":{"name":"Old","plan":"","priceText":"5","currency":"USD","periodKind":"monthly",
         "periodDays":0,"anchorDate":0,"category":"other","status":"active"}}
        """
        let record = try JSONDecoder().decode(SyncRecord.self, from: Data(json.utf8))
        let subscription = try #require(record.subscriptionValue)
        #expect(subscription.name == "Old")
        #expect(subscription.note == "")
        #expect(subscription.trialEndDate == nil)
    }
}
