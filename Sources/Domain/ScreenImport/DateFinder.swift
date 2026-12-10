import Foundation

struct DateMatch: Equatable {
    var date: Date
    var range: NSRange
}

/// Month names in every language the app ships in, so a screenshot taken on a German or Russian phone reads too.
/// Names are compared lowercase and without accents ("März" and "marz" are the same word).
enum MonthNames {
    private static let names: [Int: [String]] = [
        1: ["january", "jan", "januar", "janner", "janvier", "janv", "enero", "ene", "gennaio", "gen", "janeiro", "januari",
            "stycznia", "styczen", "sty", "января", "январь", "янв"],
        2: ["february", "feb", "februar", "fevrier", "fevr", "febrero", "febbraio", "fevereiro", "fev", "februari",
            "lutego", "luty", "lut", "февраля", "февраль", "фев"],
        3: ["march", "mar", "marz", "mars", "marzo", "marco", "maart", "mrt", "marca", "marzec", "марта", "март"],
        4: ["april", "apr", "avril", "avr", "abril", "abr", "aprile", "kwietnia", "kwiecien", "kwi", "апреля", "апрель"],
        5: ["may", "mai", "mayo", "maggio", "mag", "maio", "mei", "maja", "maj", "мая", "май"],
        6: ["june", "jun", "juni", "juin", "junio", "giugno", "giu", "junho", "czerwca", "czerwiec", "cze", "июня", "июнь", "июн"],
        7: ["july", "jul", "juli", "juillet", "juil", "julio", "luglio", "lug", "julho", "lipca", "lipiec", "lip", "июля", "июль"],
        8: ["august", "aug", "agosto", "ago", "aout", "augustus", "sierpnia", "sierpien", "sie", "августа", "август", "авг"],
        9: ["september", "sep", "sept", "septembre", "septiembre", "setiembre", "settembre", "set", "setembro", "wrzesnia",
            "wrzesien", "wrz", "сентября", "сентябрь", "сен"],
        10: ["october", "oct", "oktober", "okt", "octobre", "octubre", "ottobre", "ott", "outubro", "out", "pazdziernika",
             "pazdziernik", "paz", "октября", "октябрь", "окт"],
        11: ["november", "nov", "novembre", "noviembre", "novembro", "listopada", "listopad", "lis", "ноября", "ноябрь", "ноя"],
        12: ["december", "dec", "dezember", "dez", "decembre", "diciembre", "dic", "dicembre", "dezembro", "grudnia", "grudzien",
             "gru", "декабря", "декабрь", "дек"],
    ]

    static let lookup: [String: Int] = {
        var result: [String: Int] = [:]
        for (month, words) in names {
            for word in words { result[fold(word)] = month }
        }
        return result
    }()

    static func fold(_ word: String) -> String {
        word.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
    }

    static func month(for word: String) -> Int? { lookup[fold(word)] }
}

/// Finds a date written with a month name (`Jun 12, 2025`, `12. Juni 2025`, `12 de junio de 2025`, `12 июня 2025 г.`)
/// or as `2025-06-12`. Numeric day/month dates such as 04/05/2025 are ambiguous, so they are not read.
enum DateFinder {
    private static let dayFirst = #"(?<![\d.,])(\d{1,2})(?:st|nd|rd|th|er|º|°)?\.?\s+(?:de\s+|of\s+)?(\p{L}{3,})\.?(?:,?\s*(?:de\s+|del\s+)?(\d{4}))?"#
    private static let monthFirst = #"(\p{L}{3,})\.?\s+(\d{1,2})(?:st|nd|rd|th)?\b(?![\d:])(?:,?\s*(\d{4}))?"#

    /// - Parameter preferPast: for an expiry date written without a year, pick the latest past occurrence
    ///   instead of the next one.
    static func find(in text: String, now: Date, calendar: Calendar, preferPast: Bool = false) -> DateMatch? {
        let found = [
            named(dayFirst, in: text, dayGroup: 1, monthGroup: 2, yearGroup: 3, now: now, calendar: calendar, preferPast: preferPast),
            named(monthFirst, in: text, dayGroup: 2, monthGroup: 1, yearGroup: 3, now: now, calendar: calendar, preferPast: preferPast),
            iso(in: text, calendar: calendar),
        ].compactMap { $0 }
        // The earliest date wins. Where two readings overlap ("się 12 czerwca 2025" also reads as "się 12"), the longer one wins.
        guard var best = found.min(by: { $0.range.location < $1.range.location }) else { return nil }
        for other in found where NSIntersectionRange(other.range, best.range).length > 0 && other.range.length > best.range.length {
            best = other
        }
        return best
    }

    /// The first match whose word really is a month; a word like "Premium" in "5 Premium" is skipped.
    private static func named(
        _ pattern: String, in text: String, dayGroup: Int, monthGroup: Int, yearGroup: Int,
        now: Date, calendar: Calendar, preferPast: Bool
    ) -> DateMatch? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
        let whole = NSRange(text.startIndex..., in: text)
        for result in regex.matches(in: text, range: whole) {
            guard let dayRange = Range(result.range(at: dayGroup), in: text),
                  let monthRange = Range(result.range(at: monthGroup), in: text),
                  let day = Int(text[dayRange]),
                  let month = MonthNames.month(for: String(text[monthRange]))
            else { continue }

            var year: Int?
            if let yearRange = Range(result.range(at: yearGroup), in: text) { year = Int(text[yearRange]) }
            if let date = resolve(year: year, month: month, day: day, now: now, calendar: calendar, preferPast: preferPast) {
                return DateMatch(date: date, range: result.range)
            }
        }
        return nil
    }

    private static func iso(in text: String, calendar: Calendar) -> DateMatch? {
        guard let regex = try? NSRegularExpression(pattern: #"\b(\d{4})-(\d{2})-(\d{2})\b"#),
              let result = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let y = Range(result.range(at: 1), in: text), let m = Range(result.range(at: 2), in: text),
              let d = Range(result.range(at: 3), in: text),
              let year = Int(text[y]), let month = Int(text[m]), let day = Int(text[d]),
              let date = build(year: year, month: month, day: day, calendar: calendar)
        else { return nil }
        return DateMatch(date: date, range: result.range)
    }

    private static func resolve(year: Int?, month: Int, day: Int, now: Date, calendar: Calendar, preferPast: Bool) -> Date? {
        let thisYear = calendar.component(.year, from: now)
        guard let date = build(year: year ?? thisYear, month: month, day: day, calendar: calendar) else { return nil }
        guard year == nil else { return date }

        let today = calendar.startOfDay(for: now)
        if !preferPast, calendar.startOfDay(for: date) < today {
            return build(year: thisYear + 1, month: month, day: day, calendar: calendar)
        }
        if preferPast, calendar.startOfDay(for: date) > today {
            return build(year: thisYear - 1, month: month, day: day, calendar: calendar)
        }
        return date
    }

    /// Noon keeps the day stable across time zones. Returns nil for impossible dates such as 31 June.
    private static func build(year: Int, month: Int, day: Int, calendar: Calendar) -> Date? {
        guard (2000...2100).contains(year),
              let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        return check.year == year && check.month == month && check.day == day ? date : nil
    }
}
