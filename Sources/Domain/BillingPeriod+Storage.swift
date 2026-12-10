import Foundation

/// `BillingPeriod` has an associated value, which CloudKit-compatible SwiftData models cannot hold,
/// so it is stored as two plain fields.
extension BillingPeriod {
    var storageKind: String {
        switch self {
        case .weekly: "weekly"
        case .monthly: "monthly"
        case .quarterly: "quarterly"
        case .yearly: "yearly"
        case .everyDays: "everyDays"
        }
    }

    var storageDays: Int {
        if case .everyDays(let days) = self { return days }
        return 0
    }

    /// Unknown kinds (for example written by a newer app version) fall back to monthly.
    init(storageKind: String, days: Int) {
        switch storageKind {
        case "weekly": self = .weekly
        case "quarterly": self = .quarterly
        case "yearly": self = .yearly
        case "everyDays": self = .everyDays(max(days, 1))
        default: self = .monthly
        }
    }
}

