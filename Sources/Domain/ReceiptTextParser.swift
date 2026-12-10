import Foundation

/// What a shared receipt or renewal email says about a subscription. Every field may be missing;
/// the share form shows what was found and lets the user fill in the rest.
struct ParsedReceipt: Equatable, Sendable {
    var name: String?
    var price: Decimal?
    var currency: String?
    var period: BillingPeriod?
    var nextCharge: Date?
    var category: SubscriptionCategory = .other
    var catalogID: String?
}

/// Reads shared text with plain rules, on the device: no network and no AI.
enum ReceiptTextParser {
    /// Words that mark a billing period, in every language the app ships in. Checked lowercase.
    private static let periodWords: [(BillingPeriod, [String])] = [
        (.yearly, ["/yr", "/year", "per year", "a year", "yearly", "annual", "annually", "jährlich", "pro jahr", "/jahr",
                   "par an", "annuel", "/an", "al año", "anual", "all'anno", "annuale", "por ano", "per jaar", "jaarlijks",
                   "rocznie", "/rok", "в год", "/год", "ежегодно", "годовая"]),
        (.quarterly, ["quarterly", "per quarter", "every 3 months", "vierteljährlich", "trimestriel", "trimestral",
                      "trimestrale", "per kwartaal", "kwartalnie", "ежеквартально", "в квартал"]),
        (.weekly, ["/wk", "/week", "per week", "weekly", "wöchentlich", "par semaine", "semanal", "settimanale",
                   "per week", "wekelijks", "tygodniowo", "в неделю", "еженедельно"]),
        (.monthly, ["/mo", "/month", "per month", "a month", "monthly", "monatlich", "pro monat", "/monat", "par mois",
                    "mensuel", "/mois", "al mes", "mensual", "al mese", "mensile", "por mês", "mensal", "per maand",
                    "maandelijks", "miesięcznie", "/mies", "в месяц", "/мес", "ежемесячно", "месячная"]),
    ]

    static func parse(_ text: String, catalog: ServiceCatalog, now: Date, calendar: Calendar) -> ParsedReceipt {
        var result = ParsedReceipt()
        let lowered = text.lowercased()

        if let price = PriceFinder.find(in: text) {
            result.price = price.amount
            result.currency = price.currency
        }
        result.period = periodWords.first { _, words in words.contains { lowered.contains($0) } }?.0
        // A renewal date in a receipt is in the future; a purchase date in the past still anchors the schedule.
        result.nextCharge = DateFinder.find(in: text, now: now, calendar: calendar)?.date

        if let service = catalog.service(matching: text) {
            result.name = service.name
            result.category = service.category
            result.catalogID = service.id
        } else if let line = firstMeaningfulLine(of: text) {
            result.name = line
            result.category = CategoryGuesser.category(forName: line)
        }
        return result
    }

    /// The first short line with letters that is not a greeting or an address; often a subject or product name.
    private static func firstMeaningfulLine(of text: String) -> String? {
        let skipped = ["hi", "hello", "dear", "from:", "to:", "date:", "subject:", "receipt", "invoice", "order"]
        for raw in text.split(whereSeparator: \.isNewline) {
            var line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.lowercased().hasPrefix("subject:") { line = String(line.dropFirst(8)).trimmingCharacters(in: .whitespaces) }
            let lower = line.lowercased()
            guard line.count >= 2, line.contains(where: \.isLetter), !line.contains("@"), !line.contains("://"),
                  !skipped.contains(where: { lower.hasPrefix($0) }) else { continue }
            return String(line.prefix(40))
        }
        return nil
    }
}
