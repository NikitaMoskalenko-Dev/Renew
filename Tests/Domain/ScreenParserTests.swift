import Foundation
import Testing
@testable import Renew

private let now = day(2025, 5, 10)

private func noon(_ year: Int, _ month: Int, _ day: Int) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
}

private func exact(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}

private func parse(_ lines: [String]) -> [ImportCandidate] {
    SubscriptionScreenParser(now: now, calendar: utc).parse(lines: lines)
}

@Suite("Price finder")
struct PriceFinderTests {
    @Test(arguments: [
        ("$9.99", "9.99", "USD"), ("US$4", "4", "USD"), ("USD 12.50", "12.50", "USD"),
        ("9,99 €", "9.99", "EUR"), ("€9,99", "9.99", "EUR"), ("9.99€", "9.99", "EUR"),
        ("£1,299.00", "1299.00", "GBP"), ("1.299,00 €", "1299.00", "EUR"), ("CA$7.99", "7.99", "CAD"),
        ("Renews Jun 12 · $22.99/month", "22.99", "USD"),
        ("149,00 ₽", "149.00", "RUB"), ("299 руб.", "299", "RUB"), ("RUB 99", "99", "RUB"), ("79 ₴", "79", "UAH"),
        ("1 490,00 ₽", "1490.00", "RUB"), ("12\u{00A0}990 ₽", "12990", "RUB"), ("2\u{202F}499,00 zł", "2499.00", "PLN"),
    ])
    func readsAmountsNextToACurrency(text: String, amount: String, currency: String) throws {
        let match = try #require(PriceFinder.find(in: text))
        #expect(match.amount == exact(amount))
        #expect(match.currency == currency)
    }

    @Test(arguments: ["200 GB", "Jun 12, 2025", "Premium", "$0.00", "12", "9.99"])
    func ignoresNumbersWithoutACurrency(text: String) {
        #expect(PriceFinder.find(in: text) == nil)
    }

    @Test func aDayBeforeAPriceIsNotThePrice() throws {
        let match = try #require(PriceFinder.find(in: "Jun 12 $9.99"))
        #expect(match.amount == exact("9.99"))
    }

    @Test func aThreeDigitGroupIsGroupingNotDecimals() {
        #expect(PriceFinder.decimal(from: "1,299") == 1299)
        #expect(PriceFinder.decimal(from: "1.299,50") == exact("1299.50"))
        #expect(PriceFinder.decimal(from: "12,5") == exact("12.5"))
    }
}

@Suite("Date finder")
struct DateFinderTests {
    private func find(_ text: String, preferPast: Bool = false) -> Date? {
        DateFinder.find(in: text, now: now, calendar: utc, preferPast: preferPast)?.date
    }

    @Test func readsMonthNamesInBothOrders() {
        #expect(find("Renews Jun 12, 2025") == noon(2025, 6, 12))
        #expect(find("Renews 12 Jun 2025") == noon(2025, 6, 12))
        #expect(find("Renews on June 12th, 2025") == noon(2025, 6, 12))
        #expect(find("Sept 5, 2025") == noon(2025, 9, 5))
        #expect(find("2025-06-12") == noon(2025, 6, 12))
    }

    @Test func aMissingYearMeansTheNextOccurrence() {
        #expect(find("Renews Dec 5") == noon(2025, 12, 5))
        #expect(find("Renews Feb 3") == noon(2026, 2, 3))
        #expect(find("Renews May 10") == noon(2025, 5, 10))
    }

    @Test func aMissingYearOnAnExpiryMeansTheLatestPastOccurrence() {
        #expect(find("Expires Mar 3", preferPast: true) == noon(2025, 3, 3))
        #expect(find("Expired Dec 5", preferPast: true) == noon(2024, 12, 5))
    }

    @Test(arguments: ["Marketing 5", "Jun 2025", "31 Jun 2025", "Feb 30", "04/05/2025", "Premium", "Mayor 12"])
    func rejectsWhatIsNotADate(text: String) {
        #expect(find(text) == nil)
    }

    @Test func reportsWhereTheDateWas() throws {
        let text = "Renews Jun 12, 2025 · $9.99"
        let match = try #require(DateFinder.find(in: text, now: now, calendar: utc))
        #expect((text as NSString).substring(with: match.range) == "Jun 12, 2025")
    }
}

@Suite("Period words")
struct PeriodWordsTests {
    @Test func readsThePeriod() {
        #expect(PeriodWords.detect(in: "$9.99/month") == .monthly)
        #expect(PeriodWords.detect(in: "$9.99 per year") == .yearly)
        #expect(PeriodWords.detect(in: "Premium Annual") == .yearly)
        #expect(PeriodWords.detect(in: "Weekly pass") == .weekly)
        #expect(PeriodWords.detect(in: "Every 3 months") == .quarterly)
    }

    @Test func saysNothingWhenNothingIsMentioned() {
        #expect(PeriodWords.detect(in: "Premium Renews Jun 12") == nil)
    }
}

@Suite("Screen rows")
struct ScreenRowsTests {
    private func fragment(_ text: String, x: Double, y: Double, height: Double = 0.02) -> RecognizedFragment {
        RecognizedFragment(text: text, minX: x, midY: y, height: height)
    }

    @Test func joinsFragmentsOnTheSameRowLeftToRight() {
        let rows = ScreenRows.lines(from: [
            fragment("$22.99", x: 0.8, y: 0.205),
            fragment("Netflix", x: 0.1, y: 0.20),
        ])
        #expect(rows == ["Netflix $22.99"])
    }

    @Test func ordersRowsTopToBottomAndDropsBlanks() {
        let rows = ScreenRows.lines(from: [
            fragment("Premium", x: 0.1, y: 0.26),
            fragment("   ", x: 0.1, y: 0.30),
            fragment("Netflix", x: 0.1, y: 0.20),
        ])
        #expect(rows == ["Netflix", "Premium"])
    }

    @Test func rowsThatAreFarApartStayApart() {
        let rows = ScreenRows.lines(from: [fragment("A", x: 0.1, y: 0.20), fragment("B", x: 0.5, y: 0.23)])
        #expect(rows == ["A", "B"])
    }
}

@Suite("Category guesser")
struct CategoryGuesserTests {
    @Test func knowsPopularServices() {
        #expect(CategoryGuesser.category(forName: "Netflix") == .video)
        #expect(CategoryGuesser.category(forName: "Spotify") == .music)
        #expect(CategoryGuesser.category(forName: "iCloud+") == .cloud)
        #expect(CategoryGuesser.category(forName: "Xbox Game Pass") == .games)
        #expect(CategoryGuesser.category(forName: "Strava") == .fitness)
        #expect(CategoryGuesser.category(forName: "The New York Times") == .news)
        #expect(CategoryGuesser.category(forName: "Adobe Creative Cloud") == .software)
    }

    @Test func musicBeatsVideoForYouTubeMusic() {
        #expect(CategoryGuesser.category(forName: "YouTube Music") == .music)
        #expect(CategoryGuesser.category(forName: "YouTube") == .video)
    }

    @Test func matchesWholeWordsOnly() {
        #expect(CategoryGuesser.category(forName: "Maximum Effort") == .other)
        #expect(CategoryGuesser.category(forName: "Some Unknown App") == .other)
    }
}

@Suite("Subscription screen parser")
struct SubscriptionScreenParserTests {
    @Test func readsAnAppleStyleScreen() throws {
        let result = parse([
            "9:41", "Subscriptions", "Active",
            "Netflix", "Premium", "Renews Jun 12, 2025", "$22.99/month",
            "Spotify", "Family", "Renews Jul 4, 2025", "$17.99 per month",
            "iCloud+", "200 GB", "Renews May 28, 2025", "$2.99/month",
            "Strava", "Premium Annual", "Renews Aug 1, 2025", "$79.99/year",
            "Expired",
            "Old Photo App", "Monthly", "Expired Mar 3, 2025", "$4.99/month",
        ])

        #expect(result.map(\.name) == ["Netflix", "Spotify", "iCloud+", "Strava", "Old Photo App"])

        let netflix = result[0]
        #expect(netflix.plan == "Premium")
        #expect(netflix.price == exact("22.99"))
        #expect(netflix.currency == "USD")
        #expect(netflix.period == .monthly)
        #expect(!netflix.periodIsAssumed)
        #expect(netflix.nextCharge == noon(2025, 6, 12))
        #expect(netflix.category == .video)
        #expect(!netflix.isExpired)

        #expect(result[1].price == exact("17.99"))
        #expect(result[3].period == .yearly)
        #expect(result[3].price == exact("79.99"))
        #expect(result[4].isExpired)
        #expect(result[4].nextCharge == noon(2025, 3, 3))
    }

    @Test func readsPriceAndDateOnOneLine() {
        let result = parse([
            "Netflix", "Premium", "Renews 12 Jun 2025 · $22.99/month",
            "Spotify", "Family", "$17.99 per month · Renews Jul 4, 2025",
        ])

        #expect(result.map(\.name) == ["Netflix", "Spotify"])
        #expect(result.map(\.price) == [exact("22.99"), exact("17.99")])
        #expect(result.map(\.nextCharge) == [noon(2025, 6, 12), noon(2025, 7, 4)])
    }

    @Test func readsAPriceThatSitsOnTheNameRow() {
        // OCR rows after merging: the price is on the same row as the name, the plan below.
        let result = parse(["Netflix $22.99", "Premium", "Renews Jun 12, 2025", "Spotify $17.99", "Family", "Renews Jul 4, 2025"])

        #expect(result.map(\.name) == ["Netflix", "Spotify"])
        #expect(result.map(\.plan) == ["Premium", "Family"])
        #expect(result.map(\.price) == [exact("22.99"), exact("17.99")])
    }

    @Test func aPriceOnItsOwnLineDoesNotTurnTheNextNameIntoAPlan() {
        let result = parse(["Netflix", "$22.99", "Renews Jun 12, 2025", "Spotify", "$17.99", "Renews Jul 4, 2025"])
        #expect(result.map(\.name) == ["Netflix", "Spotify"])
        #expect(result.map(\.plan) == ["", ""])
    }

    @Test func readsEuroPricesAndYearsWithoutAYear() {
        let result = parse([
            "Netflix", "Standard", "Renews 12 Jun 2025", "15,49 €/month",
            "Disney+", "Premium", "Renews 3 July", "99,99 € per year",
        ])

        #expect(result.map(\.currency) == ["EUR", "EUR"])
        #expect(result.map(\.price) == [exact("15.49"), exact("99.99")])
        #expect(result[1].nextCharge == noon(2025, 7, 3))
        #expect(result[1].period == .yearly)
    }

    @Test func aMissingPriceBecomesARowThatNeedsReview() {
        let result = parse(["Disney+", "Standard", "Renews Jun 9, 2025"])

        #expect(result.count == 1)
        #expect(result[0].price == nil)
        #expect(result[0].needsReview)
        #expect(result[0].nextCharge == noon(2025, 6, 9))
    }

    @Test func saysWhenThePeriodWasAssumed() {
        let result = parse(["Netflix", "Premium", "Renews Jun 12, 2025", "$22.99"])

        #expect(result[0].period == .monthly)
        #expect(result[0].periodIsAssumed)
    }

    @Test func anExpiryUnderActiveIsStillAnEndedSubscription() {
        // Apple shows "Expires" for a subscription that was cancelled but is paid until that date.
        let result = parse(["Active", "Calm", "Premium", "Expires Jun 20, 2025", "$69.99/year"])
        #expect(result[0].isExpired)
    }

    @Test func ignoresScreenFurnitureAndFooters() {
        let result = parse([
            "9:41", "100", "Done", "Subscriptions", "Apple ID", "Active",
            "Netflix", "Premium", "Renews Jun 12, 2025", "$22.99/month",
            "Subscriptions are managed through your Apple ID and billed to your payment method on file.",
        ])
        #expect(result.map(\.name) == ["Netflix"])
    }

    @Test func aScreenWithoutSubscriptionsGivesNothing() {
        #expect(parse(["Hello world", "Nice sunset", "Photo from the beach"]).isEmpty)
        #expect(parse([]).isEmpty)
    }

    @Test func aCardWithoutMetaLinesDoesNotSwallowTheNextOne() {
        // The first card lost its price and date; it is dropped and the second one is still read.
        let result = parse(["Lost App", "Plan", "Netflix", "Premium", "Renews Jun 12, 2025", "$22.99/month"])
        #expect(result.map(\.name) == ["Netflix"])
    }

    @Test func eachCandidateGetsItsOwnIdentity() {
        let result = parse(["Alpha", "Renews Jun 1, 2025", "$1.00/month", "Beta", "Renews Jun 2, 2025", "$2.00/month"])
        #expect(Set(result.map(\.id)).count == 2)
    }
}

@Suite("Import matching")
struct ImportMatchingTests {
    private func candidate(_ name: String, plan: String = "", price: Decimal? = 10) -> ImportCandidate {
        ImportCandidate(name: name, plan: plan, price: price, nextCharge: nil, category: .other)
    }

    @Test func namesAreComparedWithoutCaseAndPunctuation() {
        #expect(ImportMatching.normalized(" NETFLIX ") == ImportMatching.normalized("netflix"))
        #expect(ImportMatching.normalized("Disney+") != ImportMatching.normalized("Disney"))
    }

    @Test func mergeDropsTheSameCardSeenTwice() {
        let merged = ImportMatching.merge([
            [candidate("Netflix", plan: "Premium"), candidate("Spotify")],
            [candidate("netflix", plan: "premium"), candidate("Hulu")],
        ])
        #expect(merged.map(\.name) == ["Netflix", "Spotify", "Hulu"])
    }

    @Test func mergeKeepsTwoPlansOfOneService() {
        let merged = ImportMatching.merge([[candidate("Apple Music", plan: "Student"), candidate("Apple Music", plan: "Family")]])
        #expect(merged.count == 2)
    }

    @Test func mergePrefersACopyWithAPrice() {
        let merged = ImportMatching.merge([[candidate("Netflix", price: nil)], [candidate("Netflix", price: 15)]])
        #expect(merged.count == 1)
        #expect(merged[0].price == 15)
    }

    @Test func detectsASubscriptionThatIsAlreadyInTheList() {
        let existing = [makeSubscription("Netflix", in: 5, from: now, price: 15)]
        #expect(ImportMatching.isAlreadyAdded(candidate("Netflix", price: 15), in: existing))
        #expect(ImportMatching.isAlreadyAdded(candidate("netflix ", price: nil), in: existing))
    }

    @Test func aDifferentPriceIsADifferentPlan() {
        let existing = [makeSubscription("Netflix", in: 5, from: now, price: 15)]
        #expect(!ImportMatching.isAlreadyAdded(candidate("Netflix", price: 22), in: existing))
        #expect(!ImportMatching.isAlreadyAdded(candidate("Hulu", price: 15), in: existing))
    }

    @Test func archivedSubscriptionsCountToo() {
        let existing = [makeSubscription("Hulu", in: 5, from: now, price: 10, status: .cancelled)]
        #expect(ImportMatching.isAlreadyAdded(candidate("Hulu", price: 10), in: existing))
    }
}
