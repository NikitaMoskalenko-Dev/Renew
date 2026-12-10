#if DEBUG
import Foundation
import Testing
@testable import Renew

@MainActor
@Suite("Mock dataset")
struct MockDataTests {
    private let now = day(2025, 5, 10)

    private func populated() throws -> InMemoryRenewRepository {
        let repository = InMemoryRenewRepository()
        try MockData.populate(repository, now: now, calendar: utc)
        return repository
    }

    @Test func fillsTheWholeApp() throws {
        let repository = try populated()
        #expect(try repository.subscriptions().count == 18)
        #expect(try repository.groups().map(\.name) == ["Family", "Flat"])
        #expect(try repository.members().count == 7)
        #expect(try repository.purchases().count == 6)
        #expect(try repository.profile().displayName == "Alex")
    }

    @Test func coversEveryStatusCategoryAndPeriod() throws {
        let subscriptions = try populated().subscriptions()

        #expect(Set(subscriptions.map(\.status)) == [.active, .paused, .cancelled])
        #expect(Set(subscriptions.map(\.category)) == Set(SubscriptionCategory.allCases))
        let kinds = Set(subscriptions.map(\.period.storageKind))
        #expect(kinds == ["weekly", "monthly", "quarterly", "yearly", "everyDays"])
    }

    @Test func hasPrivateAndSharedSubscriptions() throws {
        let subscriptions = try populated().subscriptions()
        #expect(subscriptions.contains { $0.groupID == nil })
        #expect(subscriptions.contains { $0.groupID == MockData.family.id })
        #expect(subscriptions.contains { $0.groupID == MockData.flat.id })
    }

    @Test func everyPayerBelongsToTheGroupOfTheSubscription() throws {
        let repository = try populated()
        let members = try repository.members()
        for subscription in try repository.subscriptions() {
            guard let payerID = subscription.memberID else { continue }
            let payer = try #require(members.first { $0.id == payerID })
            #expect(payer.groupID == subscription.groupID, "\(subscription.name)")
        }
    }

    @Test func everyMemberBelongsToAGroupAndEachGroupHasOneOwner() throws {
        let repository = try populated()
        let groups = try repository.groups()
        let members = try repository.members()
        #expect(members.allSatisfy { member in groups.contains { $0.id == member.groupID } })
        for group in groups {
            #expect(members.filter { $0.groupID == group.id && $0.role == .owner }.count == 1)
        }
        #expect(members.contains { $0.isKid })
        #expect(Set(members.map(\.role)) == [.owner, .editor, .viewer])
    }

    @Test func idsAreUniqueAndStable() throws {
        let first = try populated()
        let second = try populated()
        let ids = try first.subscriptions().map(\.id) + first.members().map(\.id) + first.groups().map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(ids == (try second.subscriptions().map(\.id) + second.members().map(\.id) + second.groups().map(\.id)))
    }

    @Test func datesAreRelativeToToday() throws {
        let subscriptions = try populated().subscriptions()
        let netflix = try #require(subscriptions.first { $0.name == "Netflix" })
        #expect(utc.startOfDay(for: netflix.nextCharge(onOrAfter: now, calendar: utc)) == day(2025, 5, 11))

        // Started 20 days ago: the next charge is worked out from the anchor.
        let notion = try #require(subscriptions.first { $0.name == "Notion" })
        #expect(utc.startOfDay(for: notion.nextCharge(onOrAfter: now, calendar: utc)) == day(2025, 5, 20))

        let later = utc.date(byAdding: .day, value: 40, to: now)!
        let shifted = MockData.subscriptions(now: later, calendar: utc).first { $0.name == "Netflix" }
        #expect(utc.startOfDay(for: try #require(shifted).anchorDate) == day(2025, 6, 20))
    }

    @Test func pricesAreExactDecimals() throws {
        let netflix = try #require(try populated().subscriptions().first { $0.name == "Netflix" })
        #expect(netflix.price == Decimal(string: "22.99", locale: Locale(identifier: "en_US_POSIX")))
    }

    @Test func showsInTheAppLikeRealData() throws {
        let store = AppStore(repository: try populated(), isPro: true)
        let vm = SubscriptionsViewModel(store: store, now: { day(2025, 5, 10) }, calendar: utc)

        #expect(store.groups.count == 2)
        #expect(vm.items.count == 15)   // 18 minus the paused and cancelled ones
        #expect(vm.sections.map(\.title) == ["This week", "Later"])
        #expect(store.monthlyTotal > 0)
    }

    @Test func theFreePlanShowsOnlyTheFirstGroup() throws {
        let store = AppStore(repository: try populated(), isPro: false)
        #expect(store.groups.map(\.name) == ["Family"])
        #expect(store.lockedGroupCount == 1)
    }
}
#endif
