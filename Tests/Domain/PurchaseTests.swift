import Foundation
import SwiftData
import Testing
@testable import Renew

private func price(_ text: String) -> Decimal { Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))! }

@Suite("One-time purchases: totals and months")
struct PurchaseStatsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private let purchases = [
        OneTimePurchase(name: "Gems", app: "Game", price: price("4.99"), currency: "USD", date: day(2025, 5, 3)),
        OneTimePurchase(name: "Unlock", price: price("10"), currency: "USD", date: day(2025, 5, 20)),
        OneTimePurchase(name: "Ads off", price: price("2.50"), currency: "EUR", date: day(2025, 5, 9)),
        OneTimePurchase(name: "Pass", price: price("7"), currency: "USD", date: day(2025, 2, 1)),
        OneTimePurchase(name: "Old", price: price("100"), currency: "USD", date: day(2024, 12, 31)),
    ]

    @Test func monthTotalsArePerCurrencyWithTheMainOneFirst() {
        let totals = PurchaseStats.totals(purchases, in: .month, of: day(2025, 5, 25), primary: "USD", calendar: calendar)
        #expect(totals == [CurrencyAmount(currency: "USD", amount: price("14.99")), CurrencyAmount(currency: "EUR", amount: price("2.50"))])
    }

    @Test func yearTotalsLeaveOutOtherYears() {
        let totals = PurchaseStats.totals(purchases, in: .year, of: day(2025, 5, 25), primary: "USD", calendar: calendar)
        #expect(totals.first == CurrencyAmount(currency: "USD", amount: price("21.99")))
    }

    @Test func anEmptyMonthStillShowsTheMainCurrency() {
        let totals = PurchaseStats.totals(purchases, in: .month, of: day(2025, 3, 10), primary: "EUR", calendar: calendar)
        #expect(totals == [CurrencyAmount(currency: "EUR", amount: 0)])
    }

    @Test func groupsByMonthNewestFirst() {
        let months = PurchaseStats.byMonth(purchases, calendar: calendar)
        #expect(months.count == 3)
        #expect(months[0].purchases.map(\.name) == ["Unlock", "Ads off", "Gems"])
        #expect(months[1].purchases.map(\.name) == ["Pass"])
        #expect(months[2].purchases.map(\.name) == ["Old"])
    }

    @Test func theIconLetterComesFromTheAppWhenThereIsOne() {
        #expect(OneTimePurchase(name: "gems", app: "clash", price: 1, date: .now).initial == "C")
        #expect(OneTimePurchase(name: "gems", app: " ", price: 1, date: .now).initial == "G")
    }
}

@MainActor
@Suite("One-time purchases: storage and store")
struct PurchaseStorageTests {
    private func repositories() throws -> [any RenewRepository] {
        let container = try RenewPersistence.makeContainer(inMemory: true)
        return [InMemoryRenewRepository(), SwiftDataRenewRepository(context: container.mainContext, keeping: container)]
    }

    @Test func savesEditsAndDeletesInBothRepositories() throws {
        for repository in try repositories() {
            var gems = OneTimePurchase(name: "Gems", app: "Game", price: price("4.99"), currency: "EUR", date: day(2025, 5, 3), note: "for Misha")
            let older = OneTimePurchase(name: "Older", price: 1, date: day(2025, 1, 1))
            try repository.upsert(older)
            try repository.upsert(gems)
            #expect(try repository.purchases() == [gems, older])

            gems.price = price("5.99")
            try repository.upsert(gems)
            #expect(try repository.purchases().first?.price == price("5.99"))

            try repository.deletePurchase(id: gems.id)
            #expect(try repository.purchases() == [older])
            #expect(try repository.changes(since: nil).contains { $0.kind == .purchase && $0.id == gems.id && $0.isDeleted })
        }
    }

    @Test func purchasesTravelBetweenDevices() throws {
        let ticker = Ticker()
        let container = try RenewPersistence.makeContainer(inMemory: true)
        let phone = SwiftDataRenewRepository(context: container.mainContext, now: ticker.tick, keeping: container)
        let tablet = InMemoryRenewRepository(now: ticker.tick)
        let gems = OneTimePurchase(name: "Gems", price: price("4.99"), date: day(2025, 5, 3))

        try phone.upsert(gems)
        try tablet.apply(try phone.changes(since: nil))
        #expect(try tablet.purchases() == [gems])

        try tablet.deletePurchase(id: gems.id)
        try phone.apply(try tablet.changes(since: nil))
        #expect(try phone.purchases().isEmpty)
    }

    @Test func theStoreKeepsPurchasesOutOfSubscriptionTotals() {
        let store = AppStore(subscriptions: [Subscription(name: "Music", price: 10, anchorDate: day(2025, 5, 1))])
        store.save(OneTimePurchase(name: "Gems", price: price("4.99"), currency: store.currency, date: .now))

        #expect(store.purchases.map(\.name) == ["Gems"])
        #expect(store.monthlyTotal == 10)
        #expect(store.purchaseTotalText(in: .month) == price("4.99").asCurrency(store.currency))

        store.delete(store.purchases[0])
        #expect(store.purchases.isEmpty)
    }

    @Test func theFormChecksNameAndPrice() {
        let store = AppStore()
        let form = PurchaseFormViewModel(store: store)
        #expect(!form.save())
        #expect(form.visibleNameError != nil)
        #expect(form.visiblePriceError != nil)

        form.name = "  Gems "
        form.priceText = "4,99"
        #expect(form.save())
        #expect(store.purchases.first?.name == "Gems")
        #expect(store.purchases.first?.price == price("4.99"))

        let edit = PurchaseFormViewModel(store: store, editing: store.purchases[0])
        edit.priceText = "6"
        #expect(edit.save())
        #expect(store.purchases.map(\.price) == [6])
    }
}
