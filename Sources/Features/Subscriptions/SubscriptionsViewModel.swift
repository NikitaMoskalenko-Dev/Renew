import Foundation
import Observation

@MainActor
@Observable
final class SubscriptionsViewModel {
    struct Section: Identifiable {
        let title: String
        let items: [SubscriptionListItem]
        var id: String { title }
    }

    /// Which subscriptions the list shows: everything together, only what the user pays for, or one group's.
    enum Scope: Hashable {
        case all, mine
        case group(SubscriptionGroup.ID)
    }

    var filter: SubscriptionCategory?
    var scope: Scope = .all
    var searchText = ""
    /// The row whose details sheet is open.
    var selected: SubscriptionListItem?

    private let store: AppStore
    private let nowProvider: @MainActor () -> Date
    private let calendar: Calendar

    /// `now` and `calendar` are injectable so tests do not depend on the real clock.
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

    /// Scope buttons are only worth showing once a group exists.
    var groups: [SubscriptionGroup] { store.groups }
    var showsScopes: Bool { !store.groups.isEmpty }

    /// A scope pointing at a group that has since been deleted shows everything instead.
    private var effectiveScope: Scope {
        if case .group(let id) = scope, !store.groups.contains(where: { $0.id == id }) { return .all }
        return scope
    }

    func isSelected(scope candidate: Scope) -> Bool { effectiveScope == candidate }

    private var scopedActive: [Subscription] {
        switch effectiveScope {
        case .all: store.activeSubscriptions
        case .mine: store.activeSubscriptions.filter { store.isMine($0) }
        case .group(let id): store.activeSubscriptions.filter { $0.groupID == id }
        }
    }

    /// Categories that have at least one active subscription in the scope, in a stable order.
    var categories: [SubscriptionCategory] {
        SubscriptionCategory.allCases.filter { category in
            scopedActive.contains { $0.category == category }
        }
    }

    var summary: String {
        let count = scopedActive.count
        let total = String(localized: "\(store.monthlyTotalText(scopedActive)) per month")
        return "\(total) · \(String(localized: "\(count) subscriptions"))"
    }

    /// Filtered, searched and sorted by next charge date.
    var items: [SubscriptionListItem] {
        let now = self.now
        return scopedActive
            .filter { filter == nil || $0.category == filter }
            .filter { searchText.isEmpty || $0.name.localizedCaseInsensitiveContains(searchText) }
            .map { store.listItem(for: $0, now: now, calendar: calendar, showsGroup: showsGroupNames) }
            .sorted { $0.nextCharge < $1.nextCharge }
    }

    /// A group's own list does not need to repeat the group name on every row.
    private var showsGroupNames: Bool {
        if case .group = effectiveScope { return false }
        return true
    }

    /// "This week" (next 7 days) and "Later". Empty sections are left out.
    var sections: [Section] {
        let now = self.now
        let items = self.items
        let thisWeek = items.filter { ChargeLabel.days(until: $0.nextCharge, now: now, calendar: calendar) <= 7 }
        let later = items.filter { ChargeLabel.days(until: $0.nextCharge, now: now, calendar: calendar) > 7 }
        return [
            Section(title: String(localized: "This week"), items: thisWeek),
            Section(title: String(localized: "Later"), items: later),
        ].filter { !$0.items.isEmpty }
    }

    var isEmpty: Bool { items.isEmpty }

    /// Nothing is tracked at all, as opposed to a search, scope or filter that matches nothing.
    var hasNoSubscriptions: Bool { store.activeSubscriptions.isEmpty }

    func open(_ item: SubscriptionListItem) {
        selected = item
    }

    func makeDetailViewModel(for item: SubscriptionListItem) -> SubscriptionDetailViewModel {
        SubscriptionDetailViewModel(
            subscriptionID: item.subscription.id,
            store: store,
            now: nowProvider,
            calendar: calendar
        )
    }

    func isSelected(_ category: SubscriptionCategory?) -> Bool {
        filter == category
    }

    /// `nil` means "All". Tapping the active category again clears the filter.
    func select(_ category: SubscriptionCategory?) {
        filter = (category == nil || filter == category) ? nil : category
    }
}
