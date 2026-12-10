import Foundation

/// The billing choices the forms offer.
enum PeriodChoice: String, CaseIterable, Identifiable {
    case weekly, monthly, quarterly, yearly, custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekly: String(localized: "Weekly")
        case .monthly: String(localized: "Monthly")
        case .quarterly: String(localized: "Every 3 months")
        case .yearly: String(localized: "Yearly")
        case .custom: String(localized: "Every N days")
        }
    }
}

extension PeriodChoice {
    /// The fixed-period choice for a period; nil for a custom number of days.
    init?(_ period: BillingPeriod) {
        switch period {
        case .weekly: self = .weekly
        case .monthly: self = .monthly
        case .quarterly: self = .quarterly
        case .yearly: self = .yearly
        case .everyDays: return nil
        }
    }

    var fixedPeriod: BillingPeriod? {
        switch self {
        case .weekly: .weekly
        case .monthly: .monthly
        case .quarterly: .quarterly
        case .yearly: .yearly
        case .custom: nil
        }
    }
}
