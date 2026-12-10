import Foundation
import SwiftData
import Testing
@testable import Renew

// MARK: - Storage encoding

@Suite("Billing period storage")
struct BillingPeriodStorageTests {
    @Test(arguments: [
        BillingPeriod.weekly, .monthly, .quarterly, .yearly, .everyDays(10), .everyDays(73),
    ])
    func roundTrips(period: BillingPeriod) {
        let restored = BillingPeriod(storageKind: period.storageKind, days: period.storageDays)
        #expect(restored == period)
    }

    @Test func unknownKindFallsBackToMonthly() {
        #expect(BillingPeriod(storageKind: "fortnightly", days: 0) == .monthly)
    }

    @Test func customIntervalNeverStoresZeroDays() {
        #expect(BillingPeriod(storageKind: "everyDays", days: 0) == .everyDays(1))
    }
}

// MARK: - Shared contract

/// Behaviour every repository must have. Run against both implementations.
@MainActor
private func exerciseRepositoryContract(_ repository: any RenewRepository) throws {
    let anna = Member(name: "Anna", isKid: true)
    try repository.upsert(anna)

    // Exact money, custom period, member, status and category survive a round trip.
    let original = Subscription(
        name: "Netflix", plan: "Premium", price: Decimal(string: "22.99")!, currency: "EUR",
        period: .everyDays(73), anchorDate: day(2025, 3, 14), category: .video,
        memberID: anna.id, status: .paused
    )
    try repository.upsert(original)
    #expect(try repository.subscriptions() == [original])

    // Awkward decimals must not drift (a floating-point store would turn 0.1 into 0.1000000000000000055…).
    let cheap = Subscription(name: "Tiny", price: Decimal(string: "0.1")!, anchorDate: day(2025, 1, 1))
    let huge = Subscription(name: "Big", price: Decimal(string: "123456789.87")!, anchorDate: day(2025, 1, 1))
    try repository.upsert(cheap)
    try repository.upsert(huge)
    let loaded = try repository.subscriptions()
    #expect(loaded.first { $0.name == "Tiny" }?.price == Decimal(string: "0.1"))
    #expect(loaded.first { $0.name == "Big" }?.price == Decimal(string: "123456789.87"))

    // Same id replaces, it does not duplicate, and keeps its position.
    var edited = original
    edited.price = 25
    edited.status = .active
    try repository.upsert(edited)
    let afterEdit = try repository.subscriptions()
    #expect(afterEdit.count == 3)
    #expect(afterEdit.first == edited)

    // Insertion order is kept.
    #expect(afterEdit.map(\.name) == ["Netflix", "Tiny", "Big"])

    // Delete.
    try repository.deleteSubscription(id: cheap.id)
    #expect(try repository.subscriptions().map(\.name) == ["Netflix", "Big"])

    // Members.
    #expect(try repository.members() == [anna])
    var renamed = anna
    renamed.name = "Anya"
    try repository.upsert(renamed)
    #expect(try repository.members() == [renamed])
    try repository.deleteMember(id: anna.id)
    #expect(try repository.members().isEmpty)

    // Profile: default first, then saved.
    #expect(try repository.profile().displayName == "Me")
    try repository.save(UserProfile(displayName: "Sam"))
    try repository.save(UserProfile(displayName: "Sam K"))
    #expect(try repository.profile().displayName == "Sam K")
}

@MainActor
@Suite("Repository contract")
struct RepositoryContractTests {
    @Test func inMemoryRepository() throws {
        try exerciseRepositoryContract(InMemoryRenewRepository())
    }

    @Test func swiftDataRepository() throws {
        let container = try RenewPersistence.makeContainer(inMemory: true)
        try exerciseRepositoryContract(SwiftDataRenewRepository(container: container))
    }
}

// MARK: - SwiftData specifics

@MainActor
@Suite("SwiftData persistence")
struct SwiftDataPersistenceTests {
    @Test func dataSurvivesANewRepositoryOnTheSameContainer() throws {
        let container = try RenewPersistence.makeContainer(inMemory: true)
        let first = AppStore(repository: SwiftDataRenewRepository(container: container))
        // Build the price from text: a literal like 17.99 goes through Double and is not the exact decimal.
        first.add(Subscription(name: "Spotify", price: Decimal(string: "17.99")!, anchorDate: day(2025, 5, 1)))

        // A new store over the same container behaves like the next app launch.
        let second = AppStore(repository: SwiftDataRenewRepository(container: container))
        #expect(second.subscriptions.map(\.name) == ["Spotify"])
        #expect(second.subscriptions.first?.price == Decimal(string: "17.99"))
    }

    @Test func unknownStoredValuesFallBackInsteadOfCrashing() throws {
        let container = try RenewPersistence.makeContainer(inMemory: true)
        let record = SubscriptionRecord()
        record.name = "From the future"
        record.categoryRaw = "teleportation"
        record.statusRaw = "frozen"
        record.periodKind = "fortnightly"
        record.priceText = "not a number"
        container.mainContext.insert(record)
        try container.mainContext.save()

        let loaded = try SwiftDataRenewRepository(container: container).subscriptions()
        #expect(loaded.count == 1)
        #expect(loaded[0].category == .other)
        #expect(loaded[0].status == .active)
        #expect(loaded[0].period == .monthly)
        #expect(loaded[0].price == 0)
    }
}
