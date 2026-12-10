import Foundation
import Observation

/// How the user typed the price, after checking it.
enum PriceInput: Equatable {
    case empty
    case invalid
    case notPositive
    case tooLarge
    case valid(Decimal)

    /// Accepts digits with one `.` or `,` and up to two decimals. Grouping separators are rejected on purpose:
    /// "1,299" is ambiguous between 1.299 and 1299.
    init(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { self = .empty; return }

        let allowed = trimmed.allSatisfy { $0.isASCII && ($0.isNumber || $0 == "." || $0 == ",") }
        let parts = trimmed.split(omittingEmptySubsequences: false) { $0 == "." || $0 == "," }
        guard allowed, parts.count <= 2, let whole = parts.first, !whole.isEmpty else { self = .invalid; return }
        if parts.count == 2, !(1...2).contains(parts[1].count) { self = .invalid; return }
        guard whole.count <= 7 else { self = .tooLarge; return }

        let normalized = parts.count == 2 ? "\(whole).\(parts[1])" : String(whole)
        guard let value = Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX")) else {
            self = .invalid
            return
        }
        self = value > 0 ? .valid(value) : .notPositive
    }

    var message: String? {
        switch self {
        case .valid: nil
        case .empty: String(localized: "Enter a price.")
        case .invalid: String(localized: "Use a number like 9.99.")
        case .notPositive: String(localized: "The price must be more than 0.")
        case .tooLarge: String(localized: "That price looks too high.")
        }
    }
}

/// State and validation for the subscription form: adding by hand, from the catalog, or editing.
@MainActor
@Observable
final class ManualSubscriptionViewModel {
    static let customDaysRange = 1...365

    var name = ""
    var plan = ""
    var priceText = ""
    var periodChoice: PeriodChoice = .monthly
    var customDaysText = "30"
    var chargeDate: Date
    var category: SubscriptionCategory = .other
    var currency: String
    /// A free trial: its last day becomes the first charge date.
    var hasTrial = false
    var trialEndDate: Date
    var note = ""
    var manageURL = ""
    private(set) var catalogID: String?
    /// The group the subscription is shared with. `nil` keeps it private.
    private(set) var groupID: SubscriptionGroup.ID?
    var memberID: Member.ID?

    /// Errors stay hidden until the user tries to save once.
    private(set) var attemptedSave = false
    /// Set when the repository refused the write; shown inside the form.
    private(set) var saveError: String?
    /// Set when the free plan has no room left; the view offers Pro.
    var isShowingLimit = false

    /// The subscription being edited, or nil when adding a new one.
    let editing: Subscription?
    /// The charge date shown when editing started; if it is unchanged the original anchor is kept.
    private var originalChargeDate: Date?

    private let store: AppStore
    private let calendar: Calendar

    init(store: AppStore, now: Date = .now, calendar: Calendar = .current, editing: Subscription? = nil) {
        self.store = store
        self.calendar = calendar
        self.editing = editing
        self.currency = store.currency
        self.chargeDate = now
        self.trialEndDate = calendar.date(byAdding: .day, value: 7, to: now) ?? now
        guard let editing else { return }

        name = editing.name
        plan = editing.plan
        priceText = Self.text(for: editing.price)
        (periodChoice, customDaysText) = Self.choice(for: editing.period)
        category = editing.category
        currency = editing.currency
        groupID = editing.groupID
        memberID = editing.memberID
        note = editing.note
        manageURL = editing.manageURL
        catalogID = editing.catalogID
        if editing.isInTrial(on: now, calendar: calendar), let end = editing.trialEndDate {
            hasTrial = true
            trialEndDate = end
        }
        let next = editing.nextCharge(onOrAfter: now, calendar: calendar)
        chargeDate = next
        originalChargeDate = next
    }

    /// Starts a new subscription from a catalog service and, optionally, one of its plans.
    convenience init(
        store: AppStore, service: CatalogService, plan: CatalogService.Plan?,
        now: Date = .now, calendar: Calendar = .current
    ) {
        self.init(store: store, now: now, calendar: calendar)
        name = service.name
        category = service.category
        catalogID = service.id
        guard let plan else { return }
        self.plan = plan.name
        (periodChoice, customDaysText) = Self.choice(for: plan.billingPeriod)
        // Prefer the main currency; otherwise the first currency the catalog knows, so the price is right.
        if let price = plan.price(in: currency) {
            priceText = Self.text(for: price)
        } else if let code = Currencies.common.first(where: { plan.prices[$0] != nil }), let price = plan.price(in: code) {
            currency = code
            priceText = Self.text(for: price)
        }
    }

    var isEditing: Bool { editing != nil }

    var title: String { isEditing ? String(localized: "Edit subscription") : String(localized: "New subscription") }

    var currencies: [String] {
        Currencies.options(including: currency)
    }

    private static func text(for price: Decimal) -> String {
        let value = price as NSDecimalNumber
        return value.stringValue.contains(".") ? String(format: "%.2f", value.doubleValue) : value.stringValue
    }

    private static func choice(for period: BillingPeriod) -> (PeriodChoice, String) {
        switch period {
        case .weekly: (.weekly, "30")
        case .monthly: (.monthly, "30")
        case .quarterly: (.quarterly, "30")
        case .yearly: (.yearly, "30")
        case .everyDays(let days): (.custom, String(days))
        }
    }

    var groups: [SubscriptionGroup] { store.groups }

    /// Picks the group (or `nil` for private). The payer becomes the group's owner.
    func selectGroup(_ id: SubscriptionGroup.ID?) {
        guard id != groupID else { return }
        groupID = id
        memberID = group.flatMap { store.owner(of: $0)?.id }
    }
    private var group: SubscriptionGroup? { store.groups.first { $0.id == groupID } }

    /// Who can pay: the people of the chosen group. Empty for a private subscription.
    var members: [Member] { group.map { store.members(in: $0) } ?? [] }

    // MARK: Validation

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var nameError: String? { trimmedName.isEmpty ? String(localized: "Enter a name.") : nil }

    var price: PriceInput { PriceInput(priceText) }

    var priceError: String? { price.message }

    var customDays: Int? {
        guard let days = Int(customDaysText.trimmingCharacters(in: .whitespaces)),
              Self.customDaysRange.contains(days) else { return nil }
        return days
    }

    var periodError: String? {
        guard periodChoice == .custom, customDays == nil else { return nil }
        return String(localized: "Enter a number of days from \(Self.customDaysRange.lowerBound) to \(Self.customDaysRange.upperBound).")
    }

    var period: BillingPeriod? {
        switch periodChoice {
        case .weekly: .weekly
        case .monthly: .monthly
        case .quarterly: .quarterly
        case .yearly: .yearly
        case .custom: customDays.map { .everyDays($0) }
        }
    }

    var isValid: Bool { nameError == nil && priceError == nil && period != nil }

    /// Error text for a field, only once the user has tried to save.
    var visibleNameError: String? { attemptedSave ? nameError : nil }
    var visiblePriceError: String? { attemptedSave ? priceError : nil }
    var visiblePeriodError: String? { attemptedSave ? periodError : nil }

    /// A hint, not a block: people may really pay for two plans of one service.
    var duplicateNotice: String? {
        let key = trimmedName.lowercased()
        guard !key.isEmpty,
              let existing = store.subscriptions.first(where: { $0.name.lowercased() == key && $0.id != editing?.id })
        else { return nil }
        return existing.status == .active
            ? String(localized: "You already track “\(existing.name)”. You can still add another.")
            : String(localized: "“\(existing.name)” is already in your list. Status: \(existing.status.title)")
    }

    /// For yearly and other non-monthly prices: what that is per month.
    var monthlyEquivalent: String? {
        guard case .valid(let value) = price, let period, period != .monthly else { return nil }
        return String(localized: "About \(period.monthlyCost(of: value).asCurrency(currency)) per month")
    }

    // MARK: Saving

    /// Adds the subscription, or saves the edits. Returns `true` when it was stored; on `false` the form stays open.
    @discardableResult
    func save() -> Bool {
        attemptedSave = true
        saveError = nil
        guard isValid, case .valid(let value) = price, let period else { return false }
        guard isEditing || store.canAddSubscription else {
            isShowingLimit = true
            return false
        }

        let anchor: Date
        if hasTrial {
            anchor = noon(of: trialEndDate)
        } else if let editing, let originalChargeDate, calendar.isDate(chargeDate, inSameDayAs: originalChargeDate),
                  editing.period == period {
            // Unchanged date and period: keep the original anchor so month-end dates stay as they were.
            anchor = editing.anchorDate
        } else {
            anchor = noon(of: chargeDate)
        }

        let subscription = Subscription(
            id: editing?.id ?? UUID(),
            name: trimmedName,
            plan: plan.trimmingCharacters(in: .whitespacesAndNewlines),
            price: value,
            currency: currency,
            period: period,
            anchorDate: anchor,
            category: category,
            memberID: group == nil ? nil : memberID,
            groupID: group?.id,
            status: editing?.status ?? .active,
            trialEndDate: hasTrial ? noon(of: trialEndDate) : nil,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            manageURL: manageURL.trimmingCharacters(in: .whitespacesAndNewlines),
            catalogID: catalogID
        )
        if let editing, editing == subscription { return true }
        store.add(subscription)

        guard let stored = store.subscription(id: subscription.id), stored == subscription else {
            saveError = store.lastError ?? String(localized: "The subscription could not be saved.")
            store.lastError = nil
            return false
        }
        return true
    }

    /// Noon keeps the calendar day stable across time zone and daylight saving shifts.
    private func noon(of date: Date) -> Date {
        calendar.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
    }
}
