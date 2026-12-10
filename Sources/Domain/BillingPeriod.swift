import Foundation

enum BillingPeriod: Hashable, Sendable {
    case weekly
    case monthly
    case quarterly
    case yearly
    case everyDays(Int)

    /// The `n`-th charge date counted from the first one. Computed from the anchor
    /// (not from the previous charge) so a charge on the 31st returns to the 31st
    /// in months that have one.
    func date(from anchor: Date, advancedBy n: Int, calendar: Calendar) -> Date {
        let result: Date? = switch self {
        case .weekly: calendar.date(byAdding: .day, value: 7 * n, to: anchor)
        case .everyDays(let days): calendar.date(byAdding: .day, value: max(days, 1) * n, to: anchor)
        case .monthly: calendar.date(byAdding: .month, value: n, to: anchor)
        case .quarterly: calendar.date(byAdding: .month, value: 3 * n, to: anchor)
        case .yearly: calendar.date(byAdding: .year, value: n, to: anchor)
        }
        return result ?? anchor
    }

    /// Rough number of periods between two dates, used to skip ahead quickly.
    func estimatedPeriods(from anchor: Date, to target: Date, calendar: Calendar) -> Int {
        guard target > anchor else { return 0 }
        let parts = calendar.dateComponents([.day, .month, .year], from: anchor, to: target)
        let days = parts.day ?? 0
        let months = parts.month ?? 0
        let years = parts.year ?? 0
        switch self {
        case .weekly:
            let total = calendar.dateComponents([.day], from: anchor, to: target).day ?? days
            return total / 7
        case .everyDays(let step):
            let total = calendar.dateComponents([.day], from: anchor, to: target).day ?? days
            return total / max(step, 1)
        case .monthly: return years * 12 + months
        case .quarterly: return (years * 12 + months) / 3
        case .yearly: return years
        }
    }

    /// Converts one charge into a monthly cost. Multiplies before dividing, because
    /// a pre-divided factor such as 1/12 is not exact in `Decimal` (120 / 12 would give 9.999…).
    func monthlyCost(of price: Decimal) -> Decimal {
        switch self {
        case .weekly: price * 52 / 12
        case .monthly: price
        case .quarterly: price / 3
        case .yearly: price / 12
        case .everyDays(let days): price * 365 / (Decimal(max(days, 1)) * 12)
        }
    }

    var perLabel: String {
        switch self {
        case .weekly: String(localized: "per week")
        case .monthly: String(localized: "per month")
        case .quarterly: String(localized: "per quarter")
        case .yearly: String(localized: "per year")
        case .everyDays(let days): String(localized: "every \(days) days")
        }
    }

    /// Short adjective for lists: "monthly", "every 14 days".
    var adjective: String {
        switch self {
        case .weekly: String(localized: "weekly")
        case .monthly: String(localized: "monthly")
        case .quarterly: String(localized: "quarterly")
        case .yearly: String(localized: "yearly")
        case .everyDays(let days): String(localized: "every \(days) days")
        }
    }
}
