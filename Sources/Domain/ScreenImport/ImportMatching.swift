import Foundation

enum ImportMatching {
    /// Lowercase letters and digits only, plus "+", so "Disney+" and "Disney" stay different but "NETFLIX " and "Netflix" match.
    static func normalized(_ name: String) -> String {
        name.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "+" }
    }

    /// Joins the results of several screenshots. Scrolled screenshots overlap, so the same card can appear twice.
    /// A copy that has a price replaces one that does not.
    static func merge(_ groups: [[ImportCandidate]]) -> [ImportCandidate] {
        var result: [ImportCandidate] = []
        var index: [String: Int] = [:]
        for candidate in groups.flatMap({ $0 }) {
            let key = normalized(candidate.name) + "|" + normalized(candidate.plan)
            if let existing = index[key] {
                if result[existing].price == nil, candidate.price != nil {
                    result[existing] = candidate
                }
            } else {
                index[key] = result.count
                result.append(candidate)
            }
        }
        return result
    }

    /// True when the list already holds a subscription with this name and price.
    /// The same name at another price is treated as a different plan, not a duplicate.
    static func isAlreadyAdded(_ candidate: ImportCandidate, in subscriptions: [Subscription]) -> Bool {
        let name = normalized(candidate.name)
        return subscriptions.contains { subscription in
            normalized(subscription.name) == name && (candidate.price == nil || subscription.price == candidate.price)
        }
    }
}
