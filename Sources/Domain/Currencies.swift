import Foundation

/// Currencies offered in pickers. Totals are kept per currency and never converted.
enum Currencies {
    static let common = [
        "USD", "EUR", "GBP", "CHF", "PLN", "CZK", "SEK", "NOK", "DKK", "HUF", "RON",
        "CAD", "AUD", "NZD", "JPY", "TRY", "UAH", "BYN", "KZT", "RUB", "INR", "BRL", "MXN",
    ]

    /// The device's currency when it is one we offer, otherwise US dollars.
    /// The common codes, with `code` in front when it is not one of them.
    static func options(including code: String) -> [String] {
        common.contains(code) ? common : [code] + common
    }

    static func defaultCode(for locale: Locale = .current) -> String {
        guard let code = locale.currency?.identifier, common.contains(code) else { return "USD" }
        return code
    }

    /// "EUR · Euro" in the user's language.
    static func title(for code: String, locale: Locale = .current) -> String {
        let name = locale.localizedString(forCurrencyCode: code) ?? code
        return "\(code) · \(name)"
    }
}

/// An amount with its currency, for totals that cannot be added across currencies.
struct CurrencyAmount: Hashable, Sendable {
    let currency: String
    let amount: Decimal

    var text: String { amount.asCurrency(currency) }
}
