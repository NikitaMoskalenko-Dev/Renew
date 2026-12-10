import Foundation
import Observation

/// Charges of the next 30 days, day by day.
@MainActor
@Observable
final class CalendarViewModel {
    static let days = 30

    struct Charge: Identifiable, Hashable {
        let item: SubscriptionListItem
        /// This charge ends a free trial.
        let endsTrial: Bool
        var id: String { "\(item.id)-\(item.nextCharge.timeIntervalSince1970)" }
    }

    struct Day: Identifiable {
        let date: Date
        let title: String
        let totalText: String
        let charges: [Charge]
        var id: Date { date }
    }

    var selected: SubscriptionListItem?

    private let store: AppStore
    private let nowProvider: @MainActor () -> Date
    private let calendar: Calendar

    init(store: AppStore, now: @escaping @MainActor () -> Date = { Date.now }, calendar: Calendar = .current) {
        self.store = store
        self.nowProvider = now
        self.calendar = calendar
    }

    var now: Date { nowProvider() }

    /// Every charge of an active subscription from today through day 30, grouped by day.
    var sections: [Day] {
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: Self.days, to: start) else { return [] }

        var byDay: [Date: [Charge]] = [:]
        for subscription in store.activeSubscriptions {
            // A daily custom period charges at most once a day, so this many always covers the window.
            for date in subscription.upcomingCharges(count: Self.days + 1, onOrAfter: start, calendar: calendar) where date < end {
                let day = calendar.startOfDay(for: date)
                var item = store.listItem(for: subscription, now: start, calendar: calendar)
                item = SubscriptionListItem(
                    subscription: subscription, nextCharge: date, memberName: item.memberName, groupName: item.groupName
                )
                let endsTrial = subscription.trialEndDate.map { calendar.isDate($0, inSameDayAs: date) } ?? false
                byDay[day, default: []].append(Charge(item: item, endsTrial: endsTrial))
            }
        }

        return byDay.keys.sorted().map { day in
            let charges = byDay[day, default: []].sorted { $0.item.subscription.name < $1.item.subscription.name }
            return Day(
                date: day,
                title: title(for: day, start: start),
                totalText: store.monthlyTotalText(charges.map(\.item.subscription).map(Self.oneCharge)),
                charges: charges
            )
        }
    }

    var isEmpty: Bool { sections.isEmpty }

    /// What leaves the account in the next 30 days, per currency.
    var summary: String {
        let charges = sections.flatMap(\.charges).map(\.item.subscription).map(Self.oneCharge)
        return String(localized: "Next 30 days: \(store.monthlyTotalText(charges))")
    }

    func open(_ charge: Charge) { selected = charge.item }

    func makeDetailViewModel(for item: SubscriptionListItem) -> SubscriptionDetailViewModel {
        SubscriptionDetailViewModel(subscriptionID: item.id, store: store, now: nowProvider, calendar: calendar)
    }

    /// A copy whose "monthly cost" is exactly one charge, so day totals reuse the per-currency sum.
    private static func oneCharge(_ subscription: Subscription) -> Subscription {
        var copy = subscription
        copy.period = .monthly
        return copy
    }

    private func title(for day: Date, start: Date) -> String {
        let date = day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        switch calendar.dateComponents([.day], from: start, to: day).day ?? 0 {
        case 0: return String(localized: "Today · \(date)")
        case 1: return String(localized: "Tomorrow · \(date)")
        default: return date
        }
    }
}
