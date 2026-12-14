import Foundation

struct PriceMatch: Equatable {
    var amount: Decimal
    var currency: String
    var range: NSRange
}

/// Finds an amount that is written next to a currency sign or code: `$9.99`, `9,99 €`, `EUR 9.99`.
/// A bare number is never a price, so "200 GB" and dates are left alone.
enum PriceFinder {
    /// Thousands may be grouped with `.` or `,` ("1,299.00") or with a space, as Russian, Polish and French
    /// phones write them ("1 490,00 ₽", also with a no-break space).
    private static let amount = #"(?:\d{1,3}(?:[.,]\d{3})+(?:[.,]\d{1,2})?|\d{1,3}(?:[ \x{00A0}\x{202F}]\d{3})+(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)"#
    private static let sign = #"(?:US\$|CA\$|A\$|\$|€|£|zł|₽|руб|₴|грн|₸|USD|EUR|GBP|CAD|AUD|PLN|CHF|RUB|UAH|KZT)"#

    private static let currencies: [String: String] = [
        "$": "USD", "US$": "USD", "USD": "USD", "€": "EUR", "EUR": "EUR", "£": "GBP", "GBP": "GBP",
        "CA$": "CAD", "CAD": "CAD", "A$": "AUD", "AUD": "AUD", "zł": "PLN", "PLN": "PLN", "CHF": "CHF",
        "₽": "RUB", "руб": "RUB", "RUB": "RUB", "₴": "UAH", "грн": "UAH", "UAH": "UAH", "₸": "KZT", "KZT": "KZT",
    ]

    static func find(in text: String) -> PriceMatch? {
        // The sign must not be followed by a digit in the "after" form, or "12 $9.99" would read 12 as the price.
        let before = #"(\#(sign))\s?(\#(amount))"#
        let after = #"(?<![\d.,])(\#(amount))\s?(\#(sign))(?!\s?\d)"#
        let candidates = [(before, 1, 2), (after, 2, 1)].compactMap { pattern, signGroup, amountGroup in
            match(pattern, in: text, signGroup: signGroup, amountGroup: amountGroup)
        }
        return candidates.min { $0.range.location < $1.range.location }
    }

    private static func match(_ pattern: String, in text: String, signGroup: Int, amountGroup: Int) -> PriceMatch? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let result = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let signRange = Range(result.range(at: signGroup), in: text),
              let amountRange = Range(result.range(at: amountGroup), in: text),
              let currency = currencies[String(text[signRange])],
              let value = decimal(from: String(text[amountRange])), value > 0
        else { return nil }
        return PriceMatch(amount: value, currency: currency, range: result.range)
    }

    /// The last separator followed by one or two digits is the decimal point; any other separator is grouping.
    static func decimal(from text: String) -> Decimal? {
        let text = text.filter { !$0.isWhitespace }
        var normalized = text
        if let index = text.lastIndex(where: { $0 == "." || $0 == "," }) {
            let fraction = text[text.index(after: index)...]
            let whole = text[..<index].filter { $0 != "." && $0 != "," }
            normalized = (1...2).contains(fraction.count) ? "\(whole).\(fraction)" : whole + fraction
        }
        return Decimal(string: normalized, locale: Locale(identifier: "en_US_POSIX"))
    }
}
