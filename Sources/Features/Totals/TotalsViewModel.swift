import Foundation
import Observation

@MainActor
@Observable
final class TotalsViewModel {
    enum Period: String, CaseIterable, Identifiable {
        case month, year
        var id: Self { self }

        var title: String {
            switch self {
            case .month: String(localized: "Month")
            case .year: String(localized: "Year")
            }
        }
    }

    struct CategoryBar: Identifiable {
        let category: SubscriptionCategory
        let amountText: String
        /// Share of the largest category, from 0 to 1.
        let fraction: Double
        var id: SubscriptionCategory { category }
    }

    var period: Period = .month
    /// The currency being shown. nil follows the main currency.
    var selectedCurrency: String?

    private let store: AppStore
    private let nowProvider: @MainActor () -> Date
    private let calendar: Calendar

    init(
        store: AppStore,
        now: @escaping @MainActor () -> Date = { Date.now },
        calendar: Calendar = .current
    ) {
        self.store = store
        self.nowProvider = now
        self.calendar = calendar
    }

    var now: Date { nowProvider() }

    var hasNoSubscriptions: Bool { store.activeSubscriptions.isEmpty }

    private var multiplier: Decimal { period == .month ? 1 : 12 }

    /// The chosen currency, else the main one, else the first one with spending.
    var currency: String {
        if let selectedCurrency, currencies.contains(selectedCurrency) { return selectedCurrency }
        return currencies.first ?? store.currency
    }

    /// Currencies with active spending, the main one first. The picker appears when there is more than one.
    var currencies: [String] {
        let spent = store.monthlyTotals.filter { $0.amount > 0 }.map(\.currency)
        return spent.isEmpty ? [store.currency] : spent
    }

    var showsCurrencyPicker: Bool { currencies.count > 1 }

    private var monthly: Decimal { SubscriptionStats.monthlyTotal(store.subscriptions, currency: currency) }

    /// Spending in the other currencies, which is never converted into the one shown.
    var otherCurrenciesText: String? {
        let others = store.monthlyTotals.filter { $0.currency != currency && $0.amount > 0 }
        guard !others.isEmpty else { return nil }
        let text = others.map { ($0.amount * multiplier).asCurrency($0.currency) }.joined(separator: " + ")
        return String(localized: "Also \(text), not converted")
    }

    var cardLabel: String {
        period == .month ? String(localized: "Monthly spending") : String(localized: "Yearly spending")
    }

    var cardAmount: String {
        (monthly * multiplier).asCurrency(currency)
    }

    var cardSubtitle: String {
        let count = store.activeSubscriptions.filter { $0.currency == currency }.count
        let year = String(localized: "\((monthly * 12).asCurrency(currency)) / year")
        return "\(String(localized: "\(count) active subscriptions")) · \(year)"
    }

    /// Spending per category, largest first, in the selected period.
    var categoryBars: [CategoryBar] {
        let totals = SubscriptionStats.categoryTotals(store.subscriptions, currency: currency)
        guard let largest = totals.first?.monthly, largest > 0 else { return [] }
        return totals.map { entry in
            CategoryBar(
                category: entry.category,
                amountText: (entry.monthly * multiplier).asCurrency(currency),
                fraction: Double(truncating: (entry.monthly / largest) as NSDecimalNumber)
            )
        }
    }

    /// The five most expensive active subscriptions in the shown currency, by monthly cost.
    var topItems: [SubscriptionListItem] {
        let now = self.now
        return store.activeSubscriptions
            .filter { $0.currency == currency }
            .sorted { SubscriptionStats.monthlyCost($0) > SubscriptionStats.monthlyCost($1) }
            .prefix(5)
            .map { store.listItem(for: $0, now: now, calendar: calendar) }
    }
}
