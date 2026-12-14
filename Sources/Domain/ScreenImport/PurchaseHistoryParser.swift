import Foundation

/// One purchase read from a screenshot of Apple's Purchase History, before the user confirms it.
struct PurchaseCandidate: Identifiable, Hashable, Sendable {
    let id = UUID()
    /// What was bought ("500 Gems"); the app's name when the screenshot shows no item.
    var name: String
    /// The app it was bought in. Empty when only one name was readable.
    var app: String
    var price: Decimal
    var currency: String
    var date: Date
    /// True when no date header was found above it, so `date` is just today.
    var dateIsAssumed: Bool

    var purchase: OneTimePurchase {
        OneTimePurchase(name: name, app: app, price: price, currency: currency, date: date)
    }

    /// Same purchase read twice, for example from two overlapping screenshots.
    func isSame(as other: PurchaseCandidate) -> Bool {
        name == other.name && app == other.app && price == other.price && currency == other.currency && date == other.date
    }

    /// Whether this purchase is already stored: same names, price and day.
    func matches(_ purchase: OneTimePurchase, calendar: Calendar) -> Bool {
        purchase.name.caseInsensitiveCompare(name) == .orderedSame
            && purchase.app.caseInsensitiveCompare(app) == .orderedSame
            && purchase.price == price && purchase.currency == currency
            && calendar.isDate(purchase.date, inSameDayAs: date)
    }
}

/// Reads the rows of Apple's Purchase History (Settings → your name → Media & Purchases → View Account →
/// Purchase History). The screen lists purchases under date headers; each one shows the app with its price
/// on the right and, below it, what was bought:
///
///     Dec 8, 2025
///     Clash Royale            $4.99
///     500 Gems
///
/// Free items carry no price and are skipped. Day totals ("Total $12.97") are not purchases.
struct PurchaseHistoryParser {
    let now: Date
    let calendar: Calendar

    private static let totalWords: Set<String> = ["total", "итого", "всего", "gesamt", "totale", "totaal", "razem", "suma"]
    private static let freeWords: Set<String> = [
        "free", "бесплатно", "gratis", "gratuit", "kostenlos", "gratuito", "darmowe", "bezplatnie", "bezpłatnie", "za darmo",
    ]
    /// Screen chrome that is read as text but is never an app or an item.
    private static let chrome: Set<String> = [
        "purchase history", "история покупок", "kaufhistorie", "historique d'achats", "historial de compras",
        "cronologia acquisti", "historico de compras", "aankoopgeschiedenis", "historia zakupow",
        "last 90 days", "последние 90 дней", "pending", "в ожидании", "search", "поиск", "apple account",
        "account", "учетная запись", "cancel", "отменить", "done", "готово",
    ]

    func parse(lines: [String]) -> [PurchaseCandidate] {
        var found: [PurchaseCandidate] = []
        var currentDate: Date?
        /// Plain lines since the last purchase, newest last.
        var pending: [String] = []
        var index = 0

        while index < lines.count {
            let line = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
            index += 1
            let folded = Self.fold(line)
            let price = PriceFinder.find(in: line)
            let date = DateFinder.find(in: line, now: now, calendar: calendar, preferPast: true)

            if Self.containsWord(of: Self.totalWords, in: folded) {
                if let date { currentDate = date.date }
                pending = []
                continue
            }
            if let date, price == nil || Self.isHeader(line, without: date.range) {
                currentDate = date.date
                pending = []
                continue
            }
            guard let price else {
                if Self.containsWord(of: Self.freeWords, in: folded) {
                    pending = []
                } else if !isChrome(line) {
                    pending = Array((pending + [line]).suffix(2))
                }
                continue
            }

            let head = Self.clean(String(line[..<(Range(price.range, in: line)?.lowerBound ?? line.endIndex)]))
            var app: String?
            var item: String?
            if !head.isEmpty {
                // "Clash Royale  $4.99", then what was bought on the next row.
                if index < lines.count, isPlain(lines[index]) {
                    app = head
                    item = Self.clean(lines[index])
                    index += 1
                } else if let previous = pending.last {
                    // The app on its own row and the price beside the item.
                    app = previous
                    item = head
                } else {
                    app = head
                }
            } else {
                app = pending.first
                item = pending.count > 1 ? pending[1] : nil
            }
            pending = []

            guard let first = item ?? app, !first.isEmpty else { continue }
            let resolvedDate = currentDate ?? calendar.startOfDay(for: now)
            found.append(PurchaseCandidate(
                name: first,
                app: item == nil ? "" : (app ?? ""),
                price: price.amount,
                currency: price.currency,
                date: resolvedDate,
                dateIsAssumed: currentDate == nil
            ))
        }
        return found
    }

    /// Candidates from several screenshots, without the ones read twice where screenshots overlap.
    static func merge(_ groups: [[PurchaseCandidate]]) -> [PurchaseCandidate] {
        var result: [PurchaseCandidate] = []
        for candidate in groups.joined() where !result.contains(where: { $0.isSame(as: candidate) }) {
            result.append(candidate)
        }
        return result
    }

    // MARK: Helpers

    /// A date header may carry the day's total on the same row ("Dec 8, 2025   $12.97"):
    /// it is a header when nothing but the date and the price has letters.
    private static func isHeader(_ line: String, without dateRange: NSRange) -> Bool {
        guard let range = Range(dateRange, in: line) else { return false }
        var rest = line
        rest.removeSubrange(range)
        if let price = PriceFinder.find(in: rest), let priceRange = Range(price.range, in: rest) {
            rest.removeSubrange(priceRange)
        }
        // Weekday names and "г." around the date are fine; a real name is longer.
        return rest.filter(\.isLetter).count < 4
    }

    private func isPlain(_ line: String) -> Bool {
        PriceFinder.find(in: line) == nil
            && DateFinder.find(in: line, now: now, calendar: calendar, preferPast: true) == nil
            && !isChrome(line)
            && !Self.containsWord(of: Self.freeWords, in: Self.fold(line))
            && !Self.containsWord(of: Self.totalWords, in: Self.fold(line))
    }

    private func isChrome(_ line: String) -> Bool {
        let folded = Self.fold(line)
        // Status bar ("9:41"), page dots and other text without at least two letters.
        return folded.filter(\.isLetter).count < 2 || Self.chrome.contains(folded)
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    private static func containsWord(of words: Set<String>, in folded: String) -> Bool {
        let tokens = folded.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        return words.contains { word in
            word.contains(" ") ? folded.contains(word) : tokens.contains(word)
        }
    }

    /// Drops separators OCR leaves around a name ("Clash Royale ·", "— 500 Gems").
    private static func clean(_ text: String) -> String {
        text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "·•-–—|:")))
    }
}
