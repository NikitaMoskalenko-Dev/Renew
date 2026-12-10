import Foundation

/// The words the parser looks for, for every language the app ships in at once: a phone's language is not known
/// from the screenshot, and the words of different languages almost never collide.
/// Written from knowledge of how Apple words these screens, not checked against real screenshots in each language.
struct ScreenVocabulary: Sendable {
    var renewWords: [String]
    var expireWords: [String]
    var activeHeaders: Set<String>
    var expiredHeaders: Set<String>
    /// Screen furniture that is never a subscription name.
    var chrome: Set<String>
    /// Little words left over once the date and the renewal word are cut out ("on", "am", "le", "el").
    var fillers: Set<String>

    static let english = ScreenVocabulary(
        renewWords: ["renews", "renewing", "renewal", "next billing", "billed"],
        expireWords: ["expires", "expired", "expiring", "ends", "ended", "cancelled", "canceled"],
        activeHeaders: ["active"],
        expiredHeaders: ["expired"],
        chrome: ["subscriptions", "subscription", "done", "settings", "edit", "back", "cancel", "search", "manage",
                 "renewal options", "family sharing", "close", "lte", "5g", "wi-fi", "sos", "apple id"],
        fillers: ["on", "at"]
    )

    static let others = ScreenVocabulary(
        renewWords: [
            "verlängert sich", "verlängerung", "verlängert", "erneuert sich", "erneuerung",
            "se renouvelle", "renouvellement", "renouvelle",
            "se renueva", "renovación", "renueva",
            "si rinnova", "rinnovo",
            "renovação", "renova",
            "wordt verlengd", "verlenging", "verlengt",
            "odnawia się", "odnowienie", "odnawia",
            "продлится", "продлевается", "продление", "обновится",
        ],
        expireWords: [
            "läuft", "abgelaufen", "endet", "gekündigt",
            "expire", "expiré", "expirée", "expirés", "expiration",
            "caduca", "caducó", "vence", "venció", "expira", "expiró", "finaliza",
            "scade", "scaduto", "scadenza", "termina",
            "expirou", "caducou",
            "verloopt", "verlopen", "eindigt",
            "wygasa", "wygasła", "wygasł", "kończy",
            "истекает", "истекла", "истёк", "закончится", "заканчивается",
        ],
        activeHeaders: ["aktiv", "aktive", "actif", "actifs", "actives", "activa", "activas", "activo", "activos",
                        "attivi", "attive", "attivo", "ativas", "ativos", "actief", "actieve", "aktywne", "активные"],
        expiredHeaders: ["abgelaufen", "abgelaufene", "expiré", "expirés", "expirées", "caducadas", "caducados", "vencidas",
                         "scaduti", "scadute", "expiradas", "expirados", "verlopen", "wygasłe", "истекшие", "истёкшие"],
        chrome: ["abonnements", "abonnement", "suscripciones", "suscripción", "abbonamenti", "abbonamento",
                 "subscrições", "abonnementen", "subskrypcje", "подписки",
                 "fertig", "terminé", "listo", "fine", "concluído", "klaar", "gotowe", "готово",
                 "einstellungen", "réglages", "ajustes", "impostazioni", "definições", "instellingen", "ustawienia", "настройки",
                 "zurück", "retour", "atrás", "indietro", "voltar", "terug", "wstecz", "назад",
                 "bearbeiten", "modifier", "editar", "modifica", "wijzig", "edytuj", "изменить",
                 "abbrechen", "annuler", "cancelar", "annulla", "annuleer", "anuluj", "отмена",
                 "suchen", "rechercher", "buscar", "cerca", "pesquisar", "zoek", "szukaj", "поиск",
                 "verwalten", "gérer", "gestionar", "gestisci", "gerir", "beheer", "zarządzaj", "управлять"],
        fillers: ["am", "le", "el", "il", "em", "op", "na", "w", "в", "de", "del", "du", "o", "the"]
    )

    static let all = ScreenVocabulary(
        renewWords: (english.renewWords + others.renewWords).sorted { $0.count > $1.count },
        expireWords: (english.expireWords + others.expireWords).sorted { $0.count > $1.count },
        activeHeaders: english.activeHeaders.union(others.activeHeaders),
        expiredHeaders: english.expiredHeaders.union(others.expiredHeaders),
        chrome: english.chrome.union(others.chrome),
        fillers: english.fillers.union(others.fillers)
    )
}

enum PeriodWords {
    private static let quarterly = [
        "3 months", "3-month", "three months", "quarter", "3 monate", "vierteljähr", "3 mois", "trimestre", "3 meses",
        "3 mesi", "3 maanden", "kwartaal", "3 miesiące", "kwartał", "3 месяца", "квартал",
    ]
    private static let yearly = [
        "/year", "per year", "yearly", "annual", "/yr", "a year", "12 months", "12-month",
        "pro jahr", "jährlich", "/jahr", "12 monate", "par an", "annuel", "/an", "12 mois",
        "al año", "por año", "anual", "/año", "12 meses", "all’anno", "all'anno", "annuale", "/anno", "12 mesi",
        "por ano", "/ano", "per jaar", "jaarlijks", "/jaar", "12 maanden", "rocznie", "/rok", "12 miesięcy",
        "в год", "ежегодно", "/год", "12 месяцев",
    ]
    private static let weekly = [
        "/week", "per week", "weekly", "/wk", "a week", "pro woche", "wöchentlich", "/woche", "par semaine", "/semaine",
        "hebdomadaire", "por semana", "semanal", "/semana", "a settimana", "settimanale", "/settimana", "wekelijks",
        "tygodniowo", "/tydzień", "в неделю", "еженедельно",
    ]
    private static let monthly = [
        "/month", "per month", "monthly", "/mo", "a month", "every month", "1 month", "1-month",
        "pro monat", "monatlich", "/monat", "1 monat", "par mois", "mensuel", "/mois", "1 mois",
        "al mes", "por mes", "mensual", "/mes", "1 mes", "al mese", "mensile", "/mese", "1 mese",
        "por mês", "mensal", "/mês", "1 mês", "per maand", "maandelijks", "/maand", "1 maand",
        "miesięcznie", "/mies", "1 miesiąc", "в месяц", "ежемесячно", "/мес", "1 месяц",
    ]

    /// Billing period named anywhere in `text`, or nil when none is mentioned.
    static func detect(in text: String) -> BillingPeriod? {
        let t = text.lowercased()
        func has(_ words: [String]) -> Bool { words.contains { t.contains($0) } }
        // Quarterly first: "3 months" also contains "month".
        if has(quarterly) { return .quarterly }
        if has(yearly) { return .yearly }
        if has(weekly) { return .weekly }
        if has(monthly) { return .monthly }
        return nil
    }
}

/// Turns the lines of an Apple "Subscriptions" screenshot into import candidates.
///
/// It reads by meaning, not by position: a card starts with a name line, may have a plan line,
/// and is filled in by the price and date lines that follow. Rows missing both a price and a date are dropped.
struct SubscriptionScreenParser {
    var vocabulary: ScreenVocabulary = .all
    var now: Date = .now
    var calendar: Calendar = .current

    private struct Card {
        var name: String
        var plan: String?
        var price: Decimal?
        var currency = "USD"
        var date: Date?
        var endsSoon = false
        /// The price shared a row with the name, so a plan line may still follow it.
        var priceOnNameLine = false
        var inExpiredSection: Bool
        var detail: [String] = []
    }

    func parse(lines: [String]) -> [ImportCandidate] {
        var cards: [Card] = []
        var current: Card?
        var inExpiredSection = false

        func flush() {
            if let card = current { cards.append(card) }
            current = nil
        }
        /// Returns true when the text started a new card.
        @discardableResult
        func addText(_ text: String) -> Bool {
            if var card = current, card.date == nil, card.plan == nil, card.price == nil || card.priceOnNameLine {
                card.plan = text
                card.detail.append(text)
                current = card
                return false
            }
            flush()
            current = Card(name: text, inExpiredSection: inExpiredSection)
            return true
        }

        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let key = Self.key(line)

            if vocabulary.activeHeaders.contains(key) { flush(); inExpiredSection = false; continue }
            if vocabulary.expiredHeaders.contains(key) { flush(); inExpiredSection = true; continue }

            let lower = line.lowercased()
            let words = Set(lower.split { !$0.isLetter }.map(String.init))
            let endsSoon = vocabulary.expireWords.contains { $0.contains(" ") ? lower.contains($0) : words.contains($0) }
            let price = PriceFinder.find(in: line)
            let date = DateFinder.find(
                in: line, now: now, calendar: calendar, preferPast: endsSoon || inExpiredSection
            )

            if price == nil, date == nil {
                if !isChrome(line, key: key) { addText(line) }
                continue
            }

            // "Netflix $22.99": whatever is left of the line once the price and date are cut out may be a name.
            let rest = remainder(of: line, removing: [price?.range, date?.range].compactMap { $0 })
            if rest.contains(where: \.isLetter), rest.filter(\.isLetter).count >= 2, !isChrome(rest, key: Self.key(rest)) {
                if addText(rest), price != nil { current?.priceOnNameLine = true }
            }
            guard var card = current else { continue }

            card.detail.append(line.replacingOccurrences(of: rest, with: ""))
            if let price, card.price == nil {
                card.price = price.amount
                card.currency = price.currency
            }
            if let date, card.date == nil {
                card.date = date.date
                card.endsSoon = endsSoon
            }
            current = card
        }
        flush()

        return cards.compactMap(candidate(from:))
    }

    private func candidate(from card: Card) -> ImportCandidate? {
        guard card.price != nil || card.date != nil else { return nil }
        let period = PeriodWords.detect(in: card.detail.joined(separator: " "))
        return ImportCandidate(
            name: card.name,
            plan: card.plan ?? "",
            price: card.price,
            currency: card.currency,
            period: period ?? .monthly,
            nextCharge: card.date,
            category: CategoryGuesser.category(forName: card.name),
            isExpired: card.inExpiredSection || card.endsSoon,
            periodIsAssumed: period == nil
        )
    }

    // MARK: Helpers

    private static func key(_ text: String) -> String {
        text.lowercased().trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
    }

    private func isChrome(_ line: String, key: String) -> Bool {
        if vocabulary.chrome.contains(key) { return true }
        if vocabulary.renewWords.contains(key) || vocabulary.expireWords.contains(key) { return true }
        if key.contains("apple id") || key.contains("app store") { return true }
        if line.filter(\.isLetter).count < 2 { return true }
        if line.split(separator: " ").count > 7 { return true }
        // Status bar clock such as 9:41.
        return line.range(of: #"^\d{1,2}:\d{2}"#, options: .regularExpression) != nil
    }

    /// The line with the matched ranges, the words around them ("Renews", "per month") and separators removed.
    private func remainder(of line: String, removing ranges: [NSRange]) -> String {
        var text = line as NSString
        for range in ranges.sorted(by: { $0.location > $1.location }) {
            text = text.replacingCharacters(in: range, with: " ") as NSString
        }
        var result = text as String
        let words = (vocabulary.renewWords + vocabulary.expireWords).map(NSRegularExpression.escapedPattern(for:))
        let patterns = [
            #"(?i)\b(?:\#(words.joined(separator: "|")))\b"#,
            #"(?i)\bper\s+(?:month|year|week)\b|/\s?\p{L}{2,9}\b|\b(?:monthly|yearly|annually|weekly)\b"#,
        ]
        for pattern in patterns {
            result = result.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
        }
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "·•|–—-,:;"))
        let trimmed = result.trimmingCharacters(in: separators)
        // Only little words are left ("am", "le", "el"): there was no name on this line.
        let leftover = trimmed.split { !$0.isLetter }.map { $0.lowercased() }
        return leftover.allSatisfy { vocabulary.fillers.contains($0) } ? "" : trimmed
    }
}
