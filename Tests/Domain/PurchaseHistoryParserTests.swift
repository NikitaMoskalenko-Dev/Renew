import Foundation
import Testing
@testable import Renew

private let now = day(2025, 12, 10)

private func noon(_ year: Int, _ month: Int, _ day: Int) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
}

private func exact(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}

private func parse(_ lines: [String]) -> [PurchaseCandidate] {
    PurchaseHistoryParser(now: now, calendar: utc).parse(lines: lines)
}

@Suite("Purchase history parser")
struct PurchaseHistoryParserTests {
    @Test func readsAnAppleStyleScreen() {
        let found = parse([
            "9:41", "Purchase History", "Last 90 Days",
            "Dec 8, 2025",
            "Clash Royale $4.99", "500 Gems",
            "Halide $59.99", "Lifetime Unlock",
            "Nov 30, 2025",
            "Telegram $1.99", "Sticker Pack",
        ])
        #expect(found.map(\.name) == ["500 Gems", "Lifetime Unlock", "Sticker Pack"])
        #expect(found.map(\.app) == ["Clash Royale", "Halide", "Telegram"])
        #expect(found.map(\.price) == [exact("4.99"), exact("59.99"), exact("1.99")])
        #expect(found.map(\.date) == [noon(2025, 12, 8), noon(2025, 12, 8), noon(2025, 11, 30)])
        #expect(found.allSatisfy { !$0.dateIsAssumed && $0.currency == "USD" })
    }

    @Test func readsARussianScreenWithRoubles() {
        let found = parse([
            "История покупок",
            "8 декабря 2025 г.",
            "Clash Royale 149,00 ₽", "Pass Royale",
            "Telegram 99 ₽", "Набор стикеров",
        ])
        #expect(found.map(\.name) == ["Pass Royale", "Набор стикеров"])
        #expect(found.map(\.price) == [exact("149"), exact("99")])
        #expect(found.allSatisfy { $0.currency == "RUB" && $0.date == noon(2025, 12, 8) })
    }

    @Test func aDateWithoutAYearIsTheLatestPastOne() {
        let found = parse(["Dec 20", "Game $2.99", "Coins"])
        #expect(found.first?.date == noon(2024, 12, 20))
    }

    @Test func skipsFreeItemsAndDayTotals() {
        let found = parse([
            "Dec 8, 2025 Total $6.98",
            "Some App", "Free",
            "Game $4.99", "Coins",
            "Total: $6.98",
            "Other App $1.99", "Hints",
        ])
        #expect(found.map(\.name) == ["Coins", "Hints"])
    }

    @Test func aHeaderMayCarryTheDayTotal() {
        let found = parse(["Mon, Dec 8, 2025 $4.99", "Game $4.99", "Coins"])
        #expect(found.map(\.name) == ["Coins"])
        #expect(found.first?.date == noon(2025, 12, 8))
    }

    @Test func readsThePriceBesideTheItemWithTheAppAbove() {
        let found = parse(["Dec 8, 2025", "Clash Royale", "500 Gems $4.99", "Dec 1, 2025"])
        #expect(found.map(\.app) == ["Clash Royale"])
        #expect(found.map(\.name) == ["500 Gems"])
    }

    @Test func aPurchaseWithOnlyOneNameHasNoApp() {
        let found = parse(["Dec 8, 2025", "Halide $59.99", "Dec 1, 2025"])
        #expect(found.map(\.name) == ["Halide"])
        #expect(found.map(\.app) == [""])
    }

    @Test func withoutADateHeaderTheDateIsTodayAndFlagged() {
        let found = parse(["Game $4.99", "Coins"])
        #expect(found.first?.dateIsAssumed == true)
        #expect(found.first?.date == utc.startOfDay(for: now))
    }

    @Test func overlappingScreenshotsAreReadOnce() {
        let first = parse(["Dec 8, 2025", "Game $4.99", "Coins", "Halide $59.99", "Unlock"])
        let second = parse(["Dec 8, 2025", "Halide $59.99", "Unlock", "Dec 1, 2025", "Telegram $1.99", "Stickers"])
        let merged = PurchaseHistoryParser.merge([first, second])
        #expect(merged.map(\.name) == ["Coins", "Unlock", "Stickers"])
    }

    @Test func findsWhatIsAlreadyStored() {
        let candidate = parse(["Dec 8, 2025", "Game $4.99", "Coins"])[0]
        let stored = OneTimePurchase(name: "coins", app: "game", price: exact("4.99"), currency: "USD", date: noon(2025, 12, 8))
        #expect(candidate.matches(stored, calendar: utc))
        var other = stored
        other.price = 5
        #expect(!candidate.matches(other, calendar: utc))
    }
}
