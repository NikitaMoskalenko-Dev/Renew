import Foundation
import Testing
@testable import Renew

struct ReceiptTextParserTests {
    private let now = day(2026, 12, 10)

    @Test func readsAnEnglishRenewalEmail() {
        let text = "Your Netflix membership renews on January 5, 2027 for $17.99/month."
        let parsed = ReceiptTextParser.parse(text, catalog: .bundled, now: now, calendar: utc)
        #expect(parsed.name == "Netflix")
        #expect(parsed.catalogID != nil)
        #expect(parsed.price == Decimal(string: "17.99"))
        #expect(parsed.currency == "USD")
        #expect(parsed.period == .monthly)
        #expect(parsed.nextCharge.map { utc.isDate($0, inSameDayAs: day(2027, 1, 5)) } == true)
    }

    @Test func readsAGermanReceipt() {
        let text = "Dein Spotify Premium Abo verlängert sich am 3. März 2027 für 10,99 € monatlich."
        let parsed = ReceiptTextParser.parse(text, catalog: .bundled, now: now, calendar: utc)
        #expect(parsed.name == "Spotify")
        #expect(parsed.price == Decimal(string: "10.99"))
        #expect(parsed.currency == "EUR")
        #expect(parsed.period == .monthly)
        #expect(parsed.nextCharge.map { utc.isDate($0, inSameDayAs: day(2027, 3, 3)) } == true)
    }

    @Test func anUnknownServiceTakesItsNameFromTheSubject() {
        let text = "Subject: Acme Tools\nThanks for subscribing. 49 PLN per year"
        let parsed = ReceiptTextParser.parse(text, catalog: .bundled, now: now, calendar: utc)
        #expect(parsed.name == "Acme Tools")
        #expect(parsed.catalogID == nil)
        #expect(parsed.price == 49)
        #expect(parsed.currency == "PLN")
        #expect(parsed.period == .yearly)
    }

    @Test func textWithoutAPriceLeavesThePriceEmpty() {
        let parsed = ReceiptTextParser.parse("hello@example.com", catalog: .bundled, now: now, calendar: utc)
        #expect(parsed.price == nil)
        #expect(parsed.name == nil)
    }
}

struct ImportInboxTests {
    private func makeInbox() -> ImportInbox {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("inbox-\(UUID().uuidString).json")
        return ImportInbox(file: JSONFile(url: url))
    }

    @Test func itemsComeOutOnceInOrder() throws {
        let inbox = makeInbox()
        let first = PendingSubscription(name: "A", price: 1, currency: "USD", period: .monthly, nextCharge: day(2027, 1, 1), category: .music)
        let second = PendingSubscription(name: "B", price: Decimal(string: "9.99")!, currency: "EUR", period: .everyDays(10),
                                         nextCharge: day(2027, 2, 1), category: .other)
        try inbox.append(first)
        try inbox.append(second)
        #expect(inbox.takeAll().map(\.name) == ["A", "B"])
        #expect(inbox.takeAll().isEmpty)
    }

    @Test func aPendingItemBecomesTheSameSubscription() {
        let item = PendingSubscription(name: "B", price: Decimal(string: "9.99")!, currency: "EUR", period: .everyDays(10),
                                       nextCharge: day(2027, 2, 1), category: .music, catalogID: "spotify")
        let subscription = item.subscription
        #expect(subscription.id == item.id)
        #expect(subscription.price == Decimal(string: "9.99"))
        #expect(subscription.period == .everyDays(10))
        #expect(subscription.category == .music)
        #expect(subscription.catalogID == "spotify")
    }
}

@MainActor
struct SharedImportTests {
    @Test func theFreePlanAddsOnlyWhatFits() {
        let now = day(2026, 12, 10)
        let existing = (1...4).map { makeSubscription("S\($0)", in: $0, from: now) }
        let store = AppStore(subscriptions: existing, isPro: false)
        let items = (1...3).map {
            PendingSubscription(name: "New \($0)", price: 5, currency: "USD", period: .monthly, nextCharge: now, category: .other)
        }
        #expect(store.addPending(items) == 2)
        #expect(store.subscriptions.count == 5)
        #expect(store.lastError != nil)
    }

    @Test func addingTheSameItemTwiceKeepsOne() {
        let store = AppStore(isPro: true)
        let item = PendingSubscription(name: "Once", price: 5, currency: "USD", period: .monthly, nextCharge: day(2027, 1, 1), category: .other)
        store.addPending([item])
        store.addPending([item])
        #expect(store.subscriptions.count == 1)
    }
}

@MainActor
struct WidgetSnapshotTests {
    @Test func theSnapshotListsActiveChargesInOrder() {
        let now = day(2026, 12, 10)
        let store = AppStore(subscriptions: [
            makeSubscription("Later", in: 3, from: now, price: 4),
            makeSubscription("Soon", in: 1, from: now, price: 6),
            makeSubscription("Paused", in: 2, from: now, status: .paused),
        ], isPro: true)
        let snapshot = WidgetSnapshotWriter.makeSnapshot(store: store, now: now, calendar: utc)
        #expect(snapshot.isPro)
        #expect(snapshot.activeCount == 2)
        #expect(snapshot.charges.prefix(2).map(\.name) == ["Soon", "Later"])
        #expect(!snapshot.charges.contains { $0.name == "Paused" })
        #expect(snapshot.charges.allSatisfy { $0.date < utc.date(byAdding: .day, value: WidgetSnapshotWriter.days, to: now)! })
        #expect(snapshot.charges(from: day(2026, 12, 12), calendar: utc).first?.name == "Later")
    }

    @Test func theSnapshotTellsTheShareExtensionWhenTheFreePlanIsFull() {
        let now = day(2026, 12, 10)
        let full = AppStore(subscriptions: (1...5).map { makeSubscription("S\($0)", in: $0, from: now) }, isPro: false)
        #expect(WidgetSnapshotWriter.makeSnapshot(store: full, now: now, calendar: utc).freeSlotsLeft == 0)
        let pro = AppStore(subscriptions: [], isPro: true)
        #expect(WidgetSnapshotWriter.makeSnapshot(store: pro, now: now, calendar: utc).freeSlotsLeft == nil)
    }

    @Test func theSnapshotSurvivesTheJSONFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("snapshot-\(UUID().uuidString).json")
        let file = JSONFile<WidgetSnapshot>(url: url)
        var snapshot = WidgetSnapshot.preview
        snapshot.generatedAt = day(2026, 12, 10)
        snapshot.charges = snapshot.charges.map { var charge = $0; charge.date = day(2026, 12, 11); return charge }
        try file.write(snapshot)
        #expect(file.read() == snapshot)
    }
}

@MainActor
struct ProStatusTests {
    @Test func aPurchaseIsRememberedAcrossLaunches() {
        let defaults = UserDefaults(suiteName: "pro-\(UUID().uuidString)")!
        let first = ProStatusStore(defaults: defaults)
        #expect(!first.isPro)
        first.purchased = true
        #expect(ProStatusStore(defaults: defaults).isPro)
    }

    @Test func theDebugSwitchDoesNotTouchThePurchase() {
        let defaults = UserDefaults(suiteName: "pro-\(UUID().uuidString)")!
        let status = ProStatusStore(defaults: defaults)
        status.debugPro = true
        #expect(!status.purchased)
        #expect(status.isPro)
    }
}
