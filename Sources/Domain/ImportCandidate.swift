import Foundation

struct ImportCandidate: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var plan: String
    /// `nil` means the price could not be read and the user has to enter it.
    var price: Decimal?
    var currency: String
    var period: BillingPeriod
    var nextCharge: Date?
    var category: SubscriptionCategory
    var isExpired: Bool
    /// The screen did not say how often it is billed, so monthly was assumed.
    var periodIsAssumed: Bool

    init(
        id: UUID = UUID(),
        name: String,
        plan: String,
        price: Decimal?,
        currency: String = "USD",
        period: BillingPeriod = .monthly,
        nextCharge: Date?,
        category: SubscriptionCategory,
        isExpired: Bool = false,
        periodIsAssumed: Bool = false
    ) {
        self.id = id
        self.name = name
        self.plan = plan
        self.price = price
        self.currency = currency
        self.period = period
        self.nextCharge = nextCharge
        self.category = category
        self.isExpired = isExpired
        self.periodIsAssumed = periodIsAssumed
    }

    var needsReview: Bool { price == nil }
}
