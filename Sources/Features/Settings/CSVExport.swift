import Foundation

/// Turns subscriptions into a CSV file that spreadsheets open as-is.
enum CSVExport {
    static let header = [
        "Name", "Plan", "Price", "Currency", "Billing", "Next charge", "Status", "Category",
        "Group", "Paid by", "Trial ends", "Note", "Manage link",
    ]

    @MainActor
    static func make(_ store: AppStore, now: Date, calendar: Calendar = .current) -> String {
        let dateFormat = Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day()
        let rows = store.subscriptions.map { subscription -> [String] in
            [
                subscription.name,
                subscription.plan,
                (subscription.price as NSDecimalNumber).stringValue,
                subscription.currency,
                subscription.period.adjective,
                subscription.status == .active
                    ? subscription.nextCharge(onOrAfter: now, calendar: calendar).formatted(dateFormat) : "",
                subscription.status.title,
                subscription.category.title,
                store.group(for: subscription)?.name ?? "",
                store.memberName(for: subscription) ?? "",
                subscription.trialEndDate?.formatted(dateFormat) ?? "",
                subscription.note,
                subscription.manageURL,
            ]
        }
        return ([header] + rows).map { $0.map(escape).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n"
    }

    /// Quotes a field when it holds a comma, quote or line break; formula prefixes are defused for spreadsheets.
    static func escape(_ field: String) -> String {
        var value = field
        if let first = value.first, "=+-@".contains(first), Decimal(string: value) == nil { value = "'" + value }
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" || $0 == "\r" }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
