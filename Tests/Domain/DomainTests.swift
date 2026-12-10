import Foundation
import Testing
@testable import Renew

private func subscription(_ period: BillingPeriod, anchor: Date, price: Decimal = 10, category: SubscriptionCategory = .other) -> Subscription {
    Subscription(name: "Test", price: price, period: period, anchorDate: anchor, category: category)
}

@Suite("Next charge date")
struct NextChargeTests {
    @Test func monthlyOnAnchorDayIsToday() {
        let sub = subscription(.monthly, anchor: day(2025, 1, 15))
        #expect(sub.nextCharge(onOrAfter: day(2025, 3, 15), calendar: utc) == day(2025, 3, 15))
    }

    @Test func monthlyAfterAnchorDayRollsToNextMonth() {
        let sub = subscription(.monthly, anchor: day(2025, 1, 15))
        #expect(sub.nextCharge(onOrAfter: day(2025, 3, 16), calendar: utc) == day(2025, 4, 15))
    }

    @Test func monthlyOn31stClampsToShortMonthsAndReturns() {
        let sub = subscription(.monthly, anchor: day(2025, 1, 31))
        #expect(sub.nextCharge(onOrAfter: day(2025, 2, 1), calendar: utc) == day(2025, 2, 28))
        #expect(sub.nextCharge(onOrAfter: day(2025, 3, 1), calendar: utc) == day(2025, 3, 31))
        #expect(sub.nextCharge(onOrAfter: day(2025, 4, 1), calendar: utc) == day(2025, 4, 30))
    }

    @Test func yearlyOnLeapDayFallsBackInCommonYears() {
        let sub = subscription(.yearly, anchor: day(2024, 2, 29))
        #expect(sub.nextCharge(onOrAfter: day(2024, 3, 1), calendar: utc) == day(2025, 2, 28))
        #expect(sub.nextCharge(onOrAfter: day(2028, 1, 1), calendar: utc) == day(2028, 2, 29))
    }

    @Test func weeklyAndCustomIntervals() {
        let weekly = subscription(.weekly, anchor: day(2025, 1, 1))
        #expect(weekly.nextCharge(onOrAfter: day(2025, 1, 9), calendar: utc) == day(2025, 1, 15))
        let custom = subscription(.everyDays(10), anchor: day(2025, 1, 1))
        #expect(custom.nextCharge(onOrAfter: day(2025, 1, 12), calendar: utc) == day(2025, 1, 21))
    }

    @Test func futureAnchorIsItsOwnNextCharge() {
        let sub = subscription(.monthly, anchor: day(2025, 6, 10))
        #expect(sub.nextCharge(onOrAfter: day(2025, 1, 1), calendar: utc) == day(2025, 6, 10))
    }

    @Test func quarterlySkipsThreeMonths() {
        let sub = subscription(.quarterly, anchor: day(2025, 1, 10))
        #expect(sub.nextCharge(onOrAfter: day(2025, 1, 11), calendar: utc) == day(2025, 4, 10))
    }
}

@Suite("Totals")
struct StatsTests {
    @Test func monthlyCostNormalizesPeriods() {
        #expect(SubscriptionStats.monthlyCost(subscription(.monthly, anchor: .now, price: 10)) == 10)
        #expect(SubscriptionStats.monthlyCost(subscription(.yearly, anchor: .now, price: 120)) == 10)
        #expect(SubscriptionStats.monthlyCost(subscription(.quarterly, anchor: .now, price: 30)) == 10)
        #expect(SubscriptionStats.monthlyCost(subscription(.weekly, anchor: .now, price: 12)) == 52)
        // 365 / 73 = 5 charges a year, so 12 × 5 = 60 a year = 5 a month.
        #expect(SubscriptionStats.monthlyCost(subscription(.everyDays(73), anchor: .now, price: 12)) == 5)
    }

    @Test func totalsIgnorePausedAndOtherCurrencies() {
        var paused = subscription(.monthly, anchor: .now, price: 100)
        paused.status = .paused
        var euro = subscription(.monthly, anchor: .now, price: 50)
        euro.currency = "EUR"
        let subs = [subscription(.monthly, anchor: .now, price: 10), paused, euro]
        #expect(SubscriptionStats.monthlyTotal(subs, currency: "USD") == 10)
        #expect(SubscriptionStats.monthlyTotal(subs, currency: "EUR") == 50)
        #expect(SubscriptionStats.yearlyTotal(subs, currency: "USD") == 120)
    }

    @Test func categoryTotalsAreSortedDescending() {
        let subs = [
            subscription(.monthly, anchor: .now, price: 5, category: .music),
            subscription(.monthly, anchor: .now, price: 20, category: .video),
            subscription(.monthly, anchor: .now, price: 10, category: .video),
        ]
        let totals = SubscriptionStats.categoryTotals(subs, currency: "USD")
        #expect(totals.map(\.category) == [.video, .music])
        #expect(totals.first?.monthly == 30)
    }
}

@Suite("Charge label")
struct ChargeLabelTests {
    @Test func labelsRelativeDays() {
        let now = day(2025, 5, 10)
        #expect(ChargeLabel.text(for: day(2025, 5, 10), now: now, calendar: utc) == "today")
        #expect(ChargeLabel.text(for: day(2025, 5, 11), now: now, calendar: utc) == "tomorrow")
        #expect(ChargeLabel.text(for: day(2025, 5, 14), now: now, calendar: utc) == "in 4 days")
        #expect(ChargeLabel.isSoon(day(2025, 5, 13), now: now, calendar: utc))
        #expect(!ChargeLabel.isSoon(day(2025, 5, 14), now: now, calendar: utc))
    }
}
