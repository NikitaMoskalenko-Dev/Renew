import Foundation

enum SubscriptionStats {
    static func monthlyCost(_ subscription: Subscription) -> Decimal {
        subscription.period.monthlyCost(of: subscription.price)
    }

    /// Active subscriptions only; totals are never mixed across currencies.
    static func monthlyTotal(_ subscriptions: [Subscription], currency: String) -> Decimal {
        subscriptions
            .filter { $0.status == .active && $0.currency == currency }
            .reduce(Decimal(0)) { $0 + monthlyCost($1) }
    }

    static func yearlyTotal(_ subscriptions: [Subscription], currency: String) -> Decimal {
        monthlyTotal(subscriptions, currency: currency) * 12
    }

    /// Monthly totals for every currency in use: `primary` first, then the rest by code.
    static func monthlyTotals(_ subscriptions: [Subscription], primary: String) -> [CurrencyAmount] {
        var totals: [String: Decimal] = [:]
        for subscription in subscriptions where subscription.status == .active {
            totals[subscription.currency, default: 0] += monthlyCost(subscription)
        }
        totals[primary, default: 0] += 0
        return totals
            .map { CurrencyAmount(currency: $0.key, amount: $0.value) }
            .sorted { lhs, rhs in
                if (lhs.currency == primary) != (rhs.currency == primary) { return lhs.currency == primary }
                return lhs.currency < rhs.currency
            }
    }

    /// "149.60 $ + 12.00 €": every currency with spending, the primary first; "0.00 $" in the primary when there is none.
    static func totalsText(_ totals: [CurrencyAmount], primary: String, multiplier: Decimal = 1) -> String {
        let spent = totals.filter { $0.amount > 0 }
        guard !spent.isEmpty else { return Decimal(0).asCurrency(primary) }
        return spent.map { ($0.amount * multiplier).asCurrency($0.currency) }.joined(separator: " + ")
    }

    static func categoryTotals(
        _ subscriptions: [Subscription],
        currency: String
    ) -> [(category: SubscriptionCategory, monthly: Decimal)] {
        var totals: [SubscriptionCategory: Decimal] = [:]
        for subscription in subscriptions where subscription.status == .active && subscription.currency == currency {
            totals[subscription.category, default: 0] += monthlyCost(subscription)
        }
        return totals
            .map { (category: $0.key, monthly: $0.value) }
            .sorted { $0.monthly > $1.monthly }
    }
}

extension Decimal {
    func asCurrency(_ code: String) -> String {
        formatted(.currency(code: code))
    }
}

enum ChargeLabel {
    static func days(until date: Date, now: Date = .now, calendar: Calendar = .current) -> Int {
        calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
    }

    static func text(for date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        let days = days(until: date, now: now, calendar: calendar)
        switch days {
        case ..<0: return String(localized: "overdue")
        case 0: return String(localized: "today")
        case 1: return String(localized: "tomorrow")
        case 2...14: return String(localized: "in \(days) days")
        default: return date.formatted(.dateTime.month(.abbreviated).day())
        }
    }

    static func isSoon(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> Bool {
        days(until: date, now: now, calendar: calendar) <= 3
    }
}
