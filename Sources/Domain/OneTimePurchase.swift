import Foundation

/// A purchase paid once, not renewed: coins in a game, a "Pro forever" unlock, a sticker pack.
/// Tracked apart from subscriptions and never counted in the monthly subscription totals.
struct OneTimePurchase: Identifiable, Hashable, Sendable {
    let id: UUID
    /// What was bought, for example "500 gems".
    var name: String
    /// The app it was bought in, for example "Clash Royale". May be empty.
    var app: String
    var price: Decimal
    var currency: String
    var date: Date
    var note: String

    init(
        id: UUID = UUID(), name: String, app: String = "", price: Decimal, currency: String = "USD",
        date: Date, note: String = ""
    ) {
        self.id = id
        self.name = name
        self.app = app
        self.price = price
        self.currency = currency
        self.date = date
        self.note = note
    }

    /// First letter for the icon: the app's when there is one, otherwise the purchase's.
    var initial: String {
        let source = app.trimmingCharacters(in: .whitespaces).isEmpty ? name : app
        return source.first.map { String($0).uppercased() } ?? "?"
    }
}

enum PurchaseStats {
    /// What was spent per currency on purchases dated in the same month (or year) as `now`, `primary` first.
    static func totals(
        _ purchases: [OneTimePurchase], in component: Calendar.Component, of now: Date, primary: String,
        calendar: Calendar = .current
    ) -> [CurrencyAmount] {
        var totals: [String: Decimal] = [primary: 0]
        for purchase in purchases where calendar.isDate(purchase.date, equalTo: now, toGranularity: component) {
            totals[purchase.currency, default: 0] += purchase.price
        }
        return totals
            .map { CurrencyAmount(currency: $0.key, amount: $0.value) }
            .sorted { lhs, rhs in
                if (lhs.currency == primary) != (rhs.currency == primary) { return lhs.currency == primary }
                return lhs.currency < rhs.currency
            }
    }

    /// Purchases grouped by month, newest month first; inside a month the newest purchase first.
    static func byMonth(_ purchases: [OneTimePurchase], calendar: Calendar = .current) -> [(month: Date, purchases: [OneTimePurchase])] {
        let grouped = Dictionary(grouping: purchases) { purchase in
            calendar.dateInterval(of: .month, for: purchase.date)?.start ?? purchase.date
        }
        return grouped
            .map { (month: $0.key, purchases: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.month > $1.month }
    }
}
