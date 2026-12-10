import Foundation
import Testing
@testable import Renew

private func at(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, minute: Int = 0) -> Date {
    utc.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

private func plan(
    _ subscriptions: [Subscription],
    settings: NotificationSettings = NotificationSettings(),
    now: Date
) -> [PlannedNotification] {
    ChargeScheduler.plan(subscriptions: subscriptions, settings: settings, now: now, calendar: utc)
}

@Suite("Upcoming charges")
struct UpcomingChargesTests {
    @Test func returnsTheNextChargesInOrder() {
        let sub = makeSubscription("A", in: 0, from: day(2025, 1, 31))
        let charges = sub.upcomingCharges(count: 3, onOrAfter: day(2025, 2, 1), calendar: utc)
        // 31 January anchor: clamped in February, back to the 31st in March.
        #expect(charges == [day(2025, 2, 28), day(2025, 3, 31), day(2025, 4, 30)])
    }

    @Test func includesAChargeDueToday() {
        let sub = makeSubscription("A", in: 0, from: day(2025, 5, 10))
        #expect(sub.upcomingCharges(count: 1, onOrAfter: day(2025, 5, 10), calendar: utc) == [day(2025, 5, 10)])
    }

    @Test func zeroCountGivesNothing() {
        let sub = makeSubscription("A", in: 1, from: day(2025, 5, 10))
        #expect(sub.upcomingCharges(count: 0, onOrAfter: day(2025, 5, 10), calendar: utc).isEmpty)
    }
}

@Suite("Charge scheduler")
struct ChargeSchedulerTests {
    private let midnight = at(2025, 5, 10)

    @Test func remindsAtTheChosenTimeTheChosenDaysBefore() {
        let sub = makeSubscription("Netflix", in: 10, from: day(2025, 5, 10), price: 20)
        let result = plan([sub], now: midnight)

        // Charge on 20 May: reminders 3 and 1 days before, at 09:00.
        #expect(result[0].fireDate == at(2025, 5, 17, hour: 9))
        #expect(result[1].fireDate == at(2025, 5, 19, hour: 9))
        #expect(result[0].title == "Netflix")
    }

    @Test func customTimeAndDays() {
        let sub = makeSubscription("A", in: 10, from: day(2025, 5, 10))
        let settings = NotificationSettings(isEnabled: true, daysBefore: [7], hour: 18, minute: 30)

        let result = plan([sub], settings: settings, now: midnight)

        #expect(result.first?.fireDate == at(2025, 5, 13, hour: 18, minute: 30))
    }

    @Test func plansTheNextTwoChargesOfEachSubscription() {
        let sub = makeSubscription("Monthly", in: 10, from: day(2025, 5, 10))
        let result = plan([sub], now: midnight)
        // Two charges (20 May and 20 June) times two reminders.
        #expect(result.count == 4)
        #expect(result.map(\.fireDate) == result.map(\.fireDate).sorted())
    }

    @Test func skipsRemindersThatAreAlreadyInThePast() {
        // Charge is tomorrow, and it is already 10:00, so today's 09:00 reminder is gone.
        let sub = makeSubscription("A", in: 1, from: day(2025, 5, 10))
        let result = plan([sub], now: at(2025, 5, 10, hour: 10))

        let thisMonth = result.filter { $0.fireDate < at(2025, 6, 1) }
        #expect(thisMonth.isEmpty)
        #expect(!result.isEmpty) // next month's reminders are still planned
    }

    @Test func aReminderLaterTodayIsKept() {
        let sub = makeSubscription("A", in: 1, from: day(2025, 5, 10))
        let result = plan([sub], now: at(2025, 5, 10, hour: 8))
        #expect(result.first?.fireDate == at(2025, 5, 10, hour: 9))
    }

    @Test func pausedAndCancelledGetNoReminders() {
        let result = plan([
            makeSubscription("Paused", in: 10, from: day(2025, 5, 10), status: .paused),
            makeSubscription("Cancelled", in: 10, from: day(2025, 5, 10), status: .cancelled),
        ], now: midnight)
        #expect(result.isEmpty)
    }

    @Test func disabledOrEmptySettingsGiveNothing() {
        let sub = makeSubscription("A", in: 10, from: day(2025, 5, 10))
        #expect(plan([sub], settings: NotificationSettings(isEnabled: false), now: midnight).isEmpty)
        #expect(plan([sub], settings: NotificationSettings(isEnabled: true, daysBefore: []), now: midnight).isEmpty)
    }

    @Test func onTheDayReminderIsSupported() {
        let sub = makeSubscription("A", in: 5, from: day(2025, 5, 10))
        let settings = NotificationSettings(isEnabled: true, daysBefore: [0])

        let result = plan([sub], settings: settings, now: midnight)

        #expect(result.first?.fireDate == at(2025, 5, 15, hour: 9))
        #expect(result.first?.body.hasSuffix("today.") == true)
    }

    @Test func textSaysWhenAndHowMuch() {
        let sub = makeSubscription("A", in: 10, from: day(2025, 5, 10), price: 20)
        let price = Decimal(20).asCurrency("USD")

        let result = plan([sub], settings: NotificationSettings(isEnabled: true, daysBefore: [1, 3]), now: midnight)

        #expect(result[0].body == "\(price) will be charged in 3 days.")
        #expect(result[1].body == "\(price) will be charged tomorrow.")
    }

    @Test func identifiersAreStableAndUnique() {
        let subs = (1...5).map { makeSubscription("S\($0)", in: $0 + 3, from: day(2025, 5, 10)) }

        let first = plan(subs, now: midnight)
        let second = plan(subs, now: midnight)

        #expect(first.map(\.id) == second.map(\.id))
        #expect(Set(first.map(\.id)).count == first.count)
        #expect(first.allSatisfy { $0.id.hasPrefix("renew.") })
    }

    @Test func staysUnderTheSystemLimitAndKeepsTheEarliest() {
        let subs = (1...100).map { makeSubscription("S\($0)", in: $0, from: day(2025, 5, 10)) }

        let result = plan(subs, now: midnight)

        #expect(result.count == ChargeScheduler.maxNotifications)
        #expect(ChargeScheduler.maxNotifications < 64)
        #expect(result.map(\.fireDate) == result.map(\.fireDate).sorted())
        // The soonest reminder overall belongs to the subscription due in 2 days (1-day reminder is day 1).
        #expect(result.first?.fireDate == at(2025, 5, 10, hour: 9) || result.first?.fireDate == at(2025, 5, 11, hour: 9))
    }

    @Test func duplicateAndNegativeDaysAreIgnored() {
        let sub = makeSubscription("A", in: 10, from: day(2025, 5, 10))
        let settings = NotificationSettings(isEnabled: true, daysBefore: [1, 1, -2])

        let result = plan([sub], settings: settings, now: midnight)

        // One valid value, two charges.
        #expect(result.count == 2)
    }

    @Test func yearlySubscriptionsAreRemindedAboutTheirNextChargeEvenIfFarAway() {
        let sub = makeSubscription("Annual", in: 200, from: day(2025, 5, 10), period: .yearly)
        let result = plan([sub], now: midnight)
        #expect(!result.isEmpty)
    }
}

@Suite("Notification settings")
struct NotificationSettingsTests {
    @Test func defaults() {
        let settings = NotificationSettings()
        #expect(settings.isEnabled)
        #expect(settings.daysBefore == [3, 1])
        #expect(settings.hour == 9)
        #expect(settings.minute == 0)
    }

    @Test func roundTripsThroughJSON() throws {
        let original = NotificationSettings(isEnabled: false, daysBefore: [0, 7], hour: 20, minute: 15)
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(NotificationSettings.self, from: data) == original)
    }
}
