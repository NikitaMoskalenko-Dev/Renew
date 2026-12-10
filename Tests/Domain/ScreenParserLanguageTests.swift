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

@Suite("Month names")
struct MonthNamesTests {
    @Test(arguments: [
        ("Juni", 6), ("März", 3), ("mär", 3), ("juil.", 7), ("févr", 2), ("août", 8), ("junio", 6), ("setiembre", 9),
        ("giugno", 6), ("março", 3), ("maart", 3), ("mrt", 3), ("czerwca", 6), ("październik", 10), ("июня", 6), ("марта", 3),
        ("Sept", 9), ("dez", 12),
    ])
    func knowsMonthsInEveryLanguage(word: String, month: Int) {
        #expect(MonthNames.month(for: word) == month)
    }

    @Test(arguments: ["Premium", "months", "Market", "Netflix", "family"])
    func ignoresOtherWords(word: String) {
        #expect(MonthNames.month(for: word) == nil)
    }
}

@Suite("Dates in other languages")
struct LocalizedDateTests {
    private func find(_ text: String) -> Date? {
        DateFinder.find(in: text, now: now, calendar: utc)?.date
    }

    @Test func readsDatesTheWayEachLanguageWritesThem() {
        #expect(find("Verlängert sich am 12. Juni 2025") == noon(2025, 6, 12))
        #expect(find("Renouvellement le 4 juil. 2025") == noon(2025, 7, 4))
        #expect(find("Se renueva el 12 de junio de 2025") == noon(2025, 6, 12))
        #expect(find("Si rinnova il 4 luglio 2025") == noon(2025, 7, 4))
        #expect(find("Renova a 12 de junho de 2025") == noon(2025, 6, 12))
        #expect(find("Verlengt op 12 juni 2025") == noon(2025, 6, 12))
        #expect(find("Odnawia się 12 czerwca 2025") == noon(2025, 6, 12))
        #expect(find("Продлится 12 июня 2025 г.") == noon(2025, 6, 12))
    }

    @Test func aMissingYearStillMeansTheNextOccurrence() {
        #expect(find("Verlängert sich am 3. März") == noon(2026, 3, 3))
        #expect(find("Продлится 3 июля") == noon(2025, 7, 3))
    }

    @Test func wordsThatAreNotMonthsAreSkippedInFavourOfARealDate() {
        #expect(find("Premium 3 Monate, verlängert sich 12 Juni 2025") == noon(2025, 6, 12))
    }
}

@Suite("Subscription screen parser in other languages")
struct LocalizedParserTests {
    private func check(
        _ lines: [String], currency: String, price: String, period: BillingPeriod,
        date: Date, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let result = parse(lines)
        #expect(result.count == 1, "lines: \(lines)", sourceLocation: sourceLocation)
        guard let item = result.first else { return }
        #expect(item.name == lines[1], sourceLocation: sourceLocation)
        #expect(item.price == exact(price), "price in \(lines)", sourceLocation: sourceLocation)
        #expect(item.currency == currency, sourceLocation: sourceLocation)
        #expect(item.period == period, "period in \(lines)", sourceLocation: sourceLocation)
        #expect(!item.periodIsAssumed, sourceLocation: sourceLocation)
        #expect(item.nextCharge == date, "date in \(lines)", sourceLocation: sourceLocation)
        #expect(!item.isExpired, sourceLocation: sourceLocation)
    }

    @Test func german() {
        check(["Aktiv", "Netflix", "Premium", "Verlängert sich am 12. Juni 2025", "22,99 $/Monat"],
              currency: "USD", price: "22.99", period: .monthly, date: noon(2025, 6, 12))
    }

    @Test func french() {
        check(["Actifs", "Spotify", "Famille", "Renouvellement le 4 juil. 2025", "17,99 €/mois"],
              currency: "EUR", price: "17.99", period: .monthly, date: noon(2025, 7, 4))
    }

    @Test func spanish() {
        check(["Activas", "Netflix", "Premium", "Se renueva el 12 de junio de 2025", "22,99 €/mes"],
              currency: "EUR", price: "22.99", period: .monthly, date: noon(2025, 6, 12))
    }

    @Test func italian() {
        check(["Attivi", "Spotify", "Family", "Si rinnova il 4 luglio 2025", "17,99 €/mese"],
              currency: "EUR", price: "17.99", period: .monthly, date: noon(2025, 7, 4))
    }

    @Test func portuguese() {
        check(["Ativas", "Netflix", "Premium", "Renova a 12 de junho de 2025", "22,99 €/mês"],
              currency: "EUR", price: "22.99", period: .monthly, date: noon(2025, 6, 12))
    }

    @Test func dutch() {
        check(["Actief", "Netflix", "Premium", "Verlengt op 12 juni 2025", "€ 22,99/maand"],
              currency: "EUR", price: "22.99", period: .monthly, date: noon(2025, 6, 12))
    }

    @Test func polish() {
        check(["Aktywne", "Netflix", "Premium", "Odnawia się 12 czerwca 2025", "22,99 zł/mies."],
              currency: "PLN", price: "22.99", period: .monthly, date: noon(2025, 6, 12))
    }

    @Test func russian() {
        check(["Активные", "Netflix", "Premium", "Продлится 12 июня 2025 г.", "9,99 €/мес."],
              currency: "EUR", price: "9.99", period: .monthly, date: noon(2025, 6, 12))
    }

    @Test func yearlyPricesInOtherLanguages() {
        #expect(parse(["Strava", "Premium", "Verlängert sich am 1. Aug. 2025", "79,99 €/Jahr"]).first?.period == .yearly)
        #expect(parse(["Strava", "Premium", "Renouvellement le 1 août 2025", "79,99 €/an"]).first?.period == .yearly)
        #expect(parse(["Strava", "Premium", "Продлится 1 августа 2025", "79,99 €/год"]).first?.period == .yearly)
    }

    @Test func expiredSectionsInOtherLanguages() {
        let german = parse(["Abgelaufen", "Alte App", "Monatlich", "Abgelaufen am 3. März 2025", "4,99 $/Monat"])
        #expect(german.first?.isExpired == true)
        #expect(german.first?.nextCharge == noon(2025, 3, 3))

        let russian = parse(["Истекшие", "Старое приложение", "Истекла 3 марта 2025 г.", "4,99 €/мес."])
        #expect(russian.first?.isExpired == true)
        #expect(russian.first?.name == "Старое приложение")
    }

    @Test func aPlanNamedLikeAFillerWordIsStillAPlan() {
        // "Family" and "Premium" must not be eaten as little words.
        let result = parse(["Spotify", "Family", "Renews Jun 12, 2025", "$17.99/month"])
        #expect(result.first?.plan == "Family")
    }

    @Test func screenFurnitureInOtherLanguagesIsNotAName() {
        let result = parse(["Fertig", "Abonnements", "Aktiv", "Netflix", "Premium", "Verlängert sich am 12. Juni 2025", "22,99 €/Monat"])
        #expect(result.map(\.name) == ["Netflix"])
    }
}
