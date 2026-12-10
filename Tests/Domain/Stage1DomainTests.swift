import Foundation
import Testing
@testable import Renew

private let posix = Locale(identifier: "en_US_POSIX")

@Suite("Totals per currency")
struct CurrencyTotalsTests {
    @Test func everyCurrencyGetsItsOwnTotalWithTheMainOneFirst() {
        var euro = makeSubscription("Spotify", in: 1, from: day(2025, 5, 10), price: 10)
        euro.currency = "EUR"
        var pound = makeSubscription("NOW", in: 1, from: day(2025, 5, 10), price: 9)
        pound.currency = "GBP"
        let dollars = makeSubscription("Netflix", in: 1, from: day(2025, 5, 10), price: 20)
        let totals = SubscriptionStats.monthlyTotals([euro, pound, dollars], primary: "EUR")
        #expect(totals.map(\.currency) == ["EUR", "GBP", "USD"])
        #expect(totals.map(\.amount) == [10, 9, 20])
    }

    @Test func aMainCurrencyWithoutSpendingIsLeftOutOfTheText() {
        let dollars = makeSubscription("Netflix", in: 1, from: day(2025, 5, 10), price: 20)
        let totals = SubscriptionStats.monthlyTotals([dollars], primary: "EUR")
        #expect(SubscriptionStats.totalsText(totals, primary: "EUR") == Decimal(20).asCurrency("USD"))
        #expect(SubscriptionStats.totalsText([], primary: "EUR") == Decimal(0).asCurrency("EUR"))
    }

    @Test func pausedSubscriptionsAreLeftOut() {
        var paused = makeSubscription("Paused", in: 1, from: day(2025, 5, 10), price: 99, status: .paused)
        paused.currency = "EUR"
        #expect(SubscriptionStats.monthlyTotals([paused], primary: "USD").map(\.currency) == ["USD"])
        #expect(SubscriptionStats.totalsText(SubscriptionStats.monthlyTotals([paused], primary: "USD"), primary: "USD")
            == Decimal(0).asCurrency("USD"))
    }

    @Test func defaultCurrencyFollowsTheDeviceWhenOffered() {
        #expect(Currencies.defaultCode(for: Locale(identifier: "de_DE")) == "EUR")
        #expect(Currencies.defaultCode(for: Locale(identifier: "en_GB")) == "GBP")
        #expect(Currencies.defaultCode(for: Locale(identifier: "ar_SA")) == "USD")
    }
}

@Suite("Free plan subscription limit")
struct SubscriptionLimitTests {
    @Test func freeStopsAtFiveAndProHasNoLimit() {
        let free = Entitlements(isPro: false)
        #expect(free.canAddSubscription(existing: 4))
        #expect(!free.canAddSubscription(existing: 5))
        #expect(free.remainingSubscriptions(existing: 3) == 2)
        #expect(free.remainingSubscriptions(existing: 9) == 0)
        #expect(Entitlements(isPro: true).canAddSubscription(existing: 1000))
        #expect(Entitlements(isPro: true).remainingSubscriptions(existing: 1000) == nil)
    }

    @MainActor
    @Test func theStoreRefusesASixthButStillSavesEdits() {
        let now = day(2025, 5, 10)
        let five = (1...5).map { makeSubscription("S\($0)", in: $0, from: now) }
        let store = AppStore(subscriptions: five, isPro: false)
        store.add(makeSubscription("Sixth", in: 1, from: now))
        #expect(store.subscriptions.count == 5)
        #expect(store.lastError != nil)

        store.lastError = nil
        var edited = five[0]
        edited.name = "Renamed"
        store.add(edited)
        #expect(store.subscription(id: edited.id)?.name == "Renamed")
        #expect(store.lastError == nil)
    }

    @MainActor
    @Test func importStopsAtTheLimit() {
        let now = day(2025, 5, 10)
        let store = AppStore(subscriptions: (1...3).map { makeSubscription("S\($0)", in: $0, from: now) }, isPro: false)
        let candidates = (1...4).map { ImportCandidate(name: "New \($0)", plan: "", price: 5, nextCharge: nil, category: .other) }
        store.add(candidates, group: nil, member: nil)
        #expect(store.subscriptions.count == 5)
    }
}

@Suite("Free trials")
struct TrialTests {
    private func trial(ending end: Date) -> Subscription {
        Subscription(name: "Trial", price: 9.99, anchorDate: end, trialEndDate: end)
    }

    @Test func isInTrialThroughItsLastDay() {
        let sub = trial(ending: day(2025, 5, 12))
        #expect(sub.isInTrial(on: day(2025, 5, 10), calendar: utc))
        #expect(sub.isInTrial(on: day(2025, 5, 12), calendar: utc))
        #expect(!sub.isInTrial(on: day(2025, 5, 13), calendar: utc))
        #expect(!Subscription(name: "A", price: 1, anchorDate: day(2025, 5, 1)).isInTrial(on: day(2025, 5, 1), calendar: utc))
    }

    @Test func theDayBeforeTheTrialEndsGetsATrialReminderInsteadOfTheUsualOnes() {
        let sub = trial(ending: day(2025, 5, 20))
        let planned = ChargeScheduler.plan(subscriptions: [sub], settings: NotificationSettings(), now: day(2025, 5, 10), calendar: utc)
        let trialOnes = planned.filter { $0.id.hasSuffix(".trial") }
        #expect(trialOnes.count == 1)
        #expect(trialOnes.first?.fireDate == utc.date(from: DateComponents(year: 2025, month: 5, day: 19, hour: 9)))
        #expect(trialOnes.first?.body.contains("tomorrow") == true)
        // The trial charge itself gets no "in 3 days" reminder; the next month's charge does.
        let regular = planned.filter { !$0.id.hasSuffix(".trial") }
        #expect(regular.allSatisfy { $0.fireDate > day(2025, 6, 1) })
    }

    @Test func whenTheDayBeforeHasPassedTheReminderComesOnTheDay() {
        let sub = trial(ending: day(2025, 5, 20))
        let now = utc.date(from: DateComponents(year: 2025, month: 5, day: 19, hour: 12))!
        let planned = ChargeScheduler.plan(subscriptions: [sub], settings: NotificationSettings(), now: now, calendar: utc)
        let trialOne = planned.first { $0.id.hasSuffix(".trial") }
        #expect(trialOne?.fireDate == utc.date(from: DateComponents(year: 2025, month: 5, day: 20, hour: 9)))
        #expect(trialOne?.body.contains("today") == true)
    }
}

@Suite("Service catalog")
struct CatalogTests {
    private static let sample = """
    {"version":1,"services":[
      {"id":"apple-tv","name":"Apple TV","category":"video","aliases":["apple tv","apple tv+"],
       "plans":[{"name":"Monthly","period":"monthly","prices":{"USD":"12.99"}}]},
      {"id":"apple-one","name":"Apple One","category":"cloud","aliases":["apple one"],"manageURL":"https://example.com/one",
       "plans":[{"name":"Individual","period":"monthly","prices":{"USD":"19.95","EUR":"19.95"}},
                {"name":"Yearly","period":"yearly","prices":{"EUR":"199"}}]},
      {"id":"odd","name":"Odd","category":"unknown-category","aliases":["odd"]}
    ]}
    """

    private var catalog: ServiceCatalog { try! ServiceCatalog.decode(Data(Self.sample.utf8)) }

    @Test func decodesServicesPlansAndUnknownCategories() {
        #expect(catalog.services.map(\.id) == ["apple-tv", "apple-one", "odd"])
        #expect(catalog.service(id: "odd")?.category == .other)
        #expect(catalog.service(id: "apple-one")?.plans[1].billingPeriod == .yearly)
        #expect(catalog.service(id: "apple-one")?.plans[0].price(in: "EUR") == Decimal(string: "19.95", locale: posix))
        #expect(catalog.service(id: "apple-tv")?.plans[0].price(in: "EUR") == nil)
    }

    @Test func groupsServicesByCategoryAlphabetically() {
        #expect(catalog.services(in: .other).map(\.id) == ["odd"])
        #expect(catalog.services(in: .music).isEmpty)
        let all = SubscriptionCategory.allCases.flatMap { catalog.services(in: $0) }
        #expect(all.count == catalog.services.count)
    }

    @Test func matchesNamesByWholeAlias() {
        #expect(catalog.service(matching: "Apple TV+")?.id == "apple-tv")
        #expect(catalog.service(matching: "My Apple One plan")?.id == "apple-one")
        #expect(catalog.service(matching: "Oddity") == nil)
    }

    @Test func searchFindsByNameAndAliasAlphabetically() {
        #expect(catalog.search("apple").map(\.id) == ["apple-one", "apple-tv"])
        #expect(catalog.search("tv+").map(\.id) == ["apple-tv"])
        #expect(catalog.search("").count == 3)
    }

    @Test func theBundledCatalogIsValid() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/catalog.json")
        let catalog = try ServiceCatalog.decode(Data(contentsOf: url))
        #expect(catalog.services.count >= 80)
        #expect(Set(catalog.services.map(\.id)).count == catalog.services.count)
        for service in catalog.services {
            #expect(!service.plans.isEmpty, "\(service.id) has no plans")
            for plan in service.plans {
                #expect(["weekly", "monthly", "quarterly", "yearly"].contains(plan.period), "\(service.id): \(plan.period)")
                for (code, _) in plan.prices {
                    #expect(Currencies.common.contains(code), "\(service.id): \(code)")
                    #expect((plan.price(in: code) ?? 0) > 0, "\(service.id): bad price")
                }
            }
        }
    }

    @Test func manageLinkPrefersTheSubscriptionsOwnThenTheCatalog() {
        var sub = Subscription(name: "Apple One", price: 1, anchorDate: day(2025, 1, 1))
        #expect(ProviderLinks.manageURL(for: sub, catalog: catalog)?.absoluteString == "https://example.com/one")
        sub.manageURL = "mysite.example/account"
        #expect(ProviderLinks.manageURL(for: sub, catalog: catalog)?.absoluteString == "https://mysite.example/account")
        sub.manageURL = ""
        sub.name = "Netflix"
        #expect(ProviderLinks.manageURL(for: sub, catalog: catalog)?.host() == "www.netflix.com")
    }
}

@Suite("CSV export")
struct CSVExportTests {
    @Test func escapesCommasQuotesLineBreaksAndFormulas() {
        #expect(CSVExport.escape("plain") == "plain")
        #expect(CSVExport.escape("a,b") == "\"a,b\"")
        #expect(CSVExport.escape("say \"hi\"") == "\"say \"\"hi\"\"\"")
        #expect(CSVExport.escape("line\nbreak") == "\"line\nbreak\"")
        #expect(CSVExport.escape("=SUM(A1)") == "'=SUM(A1)")
        #expect(CSVExport.escape("-5") == "-5")
    }

    @MainActor
    @Test func oneRowPerSubscriptionWithAHeader() {
        let now = day(2025, 5, 10)
        var note = makeSubscription("Netflix", in: 2, from: now, price: Decimal(string: "17.99", locale: posix)!)
        note.note = "shared, with \"Anna\""
        let store = AppStore(subscriptions: [note, makeSubscription("Paused", in: 1, from: now, status: .paused)])
        let lines = CSVExport.make(store, now: now, calendar: utc).components(separatedBy: "\r\n").filter { !$0.isEmpty }
        #expect(lines.count == 3)
        #expect(lines[0].hasPrefix("Name,Plan,Price,Currency"))
        #expect(lines[1].hasPrefix("Netflix,,17.99,USD,monthly,2025-05-12,Active"))
        #expect(lines[1].contains("\"shared, with \"\"Anna\"\"\""))
        #expect(lines[2].contains("Paused,,10,USD,monthly,,Paused"))
    }
}
