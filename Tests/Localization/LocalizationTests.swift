import Foundation
import Testing
@testable import Renew

private let languages = ["de", "fr", "es", "it", "pt-PT", "nl", "pl", "ru"]

/// The catalog as JSON, read from the source tree so the check also works before the app is built.
private func loadCatalog() throws -> [String: Any] {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/Localizable.xcstrings")
    let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
    return try #require((object as? [String: Any])?["strings"] as? [String: Any])
}

/// Every text a key carries in one language: the plain value, or each plural form, or each substituted form.
private func texts(_ localization: [String: Any]) -> [String] {
    var result: [String] = []
    if let unit = localization["stringUnit"] as? [String: Any], let value = unit["value"] as? String {
        result.append(value)
    }
    func plural(_ variations: [String: Any]?) {
        guard let forms = (variations?["plural"] as? [String: Any]) else { return }
        for form in forms.values {
            if let unit = (form as? [String: Any])?["stringUnit"] as? [String: Any], let value = unit["value"] as? String {
                result.append(value)
            }
        }
    }
    plural(localization["variations"] as? [String: Any])
    for substitution in (localization["substitutions"] as? [String: Any] ?? [:]).values {
        plural((substitution as? [String: Any])?["variations"] as? [String: Any])
    }
    return result
}

private func placeholders(in text: String) -> [String] {
    let regex = try! NSRegularExpression(pattern: #"%(?:\d+\$)?(?:lld|@)"#)
    return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).map {
        String(text[Range($0.range, in: text)!]).replacingOccurrences(of: #"\d+\$"#, with: "", options: .regularExpression)
    }.sorted()
}

@Suite("Localization catalog")
struct LocalizationCatalogTests {
    @Test func everyKeyIsTranslatedIntoEveryLanguage() throws {
        let strings = try loadCatalog()
        var gaps: [String] = []
        for (key, value) in strings {
            let entry = value as? [String: Any] ?? [:]
            if entry["shouldTranslate"] as? Bool == false { continue }
            let localizations = entry["localizations"] as? [String: Any] ?? [:]
            for language in languages where texts(localizations[language] as? [String: Any] ?? [:]).isEmpty {
                gaps.append("\(key) [\(language)]")
            }
        }
        #expect(gaps.isEmpty, "Missing translations: \(gaps.sorted())")
    }

    @Test func translationsKeepTheSamePlaceholders() throws {
        let strings = try loadCatalog()
        var wrong: [String] = []
        func pluralForms(_ container: [String: Any]?) -> [String] {
            ((container?["variations"] as? [String: Any])?["plural"] as? [String: Any] ?? [:]).values.compactMap {
                (($0 as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String
            }
        }
        for (key, value) in strings {
            let entry = value as? [String: Any] ?? [:]
            guard entry["shouldTranslate"] as? Bool != false else { continue }
            let localizations = entry["localizations"] as? [String: Any] ?? [:]
            for language in languages {
                let localization = localizations[language] as? [String: Any] ?? [:]
                let substitutions = (localization["substitutions"] as? [String: Any] ?? [:]).values.compactMap { $0 as? [String: Any] }
                if let sentence = (localization["stringUnit"] as? [String: Any])?["value"] as? String {
                    // With a substitution the sentence keeps the other placeholders and %#@days@ stands for the number.
                    let expected = substitutions.isEmpty ? placeholders(in: key) : placeholders(in: key).filter { $0 != "%lld" }
                    if placeholders(in: sentence) != expected || (!substitutions.isEmpty && !sentence.contains("%#@")) {
                        wrong.append("\(key) [\(language)]: \(sentence)")
                    }
                }
                for form in pluralForms(localization) where placeholders(in: form) != placeholders(in: key) {
                    wrong.append("\(key) [\(language)]: \(form)")
                }
                for substitution in substitutions {
                    for form in pluralForms(substitution) where placeholders(in: form) != ["%lld"] {
                        wrong.append("\(key) [\(language)] substitution: \(form)")
                    }
                }
            }
        }
        #expect(wrong.isEmpty, "Placeholder mismatch: \(wrong.sorted())")
    }

    @Test func pluralFormsExistForEveryCategoryTheLanguageNeeds() throws {
        let strings = try loadCatalog()
        let needs: [String: Set<String>] = [
            "en": ["one", "other"], "de": ["one", "other"], "nl": ["one", "other"], "fr": ["one", "other"],
            "es": ["one", "other"], "it": ["one", "other"], "pt-PT": ["one", "other"],
            "pl": ["one", "few", "many", "other"], "ru": ["one", "few", "many", "other"],
        ]
        var gaps: [String] = []
        for (key, value) in strings {
            let localizations = (value as? [String: Any])?["localizations"] as? [String: Any] ?? [:]
            for (language, required) in needs {
                let localization = localizations[language] as? [String: Any] ?? [:]
                var variationSets: [[String: Any]] = []
                if let plural = (localization["variations"] as? [String: Any])?["plural"] as? [String: Any] { variationSets.append(plural) }
                for substitution in (localization["substitutions"] as? [String: Any] ?? [:]).values {
                    if let plural = ((substitution as? [String: Any])?["variations"] as? [String: Any])?["plural"] as? [String: Any] {
                        variationSets.append(plural)
                    }
                }
                for set in variationSets where !required.isSubset(of: Set(set.keys)) {
                    gaps.append("\(key) [\(language)]")
                }
            }
        }
        #expect(gaps.isEmpty, "Missing plural categories: \(gaps.sorted())")
    }

    @Test func thereIsAtLeastOnePluralKeyPerKindWeShip() throws {
        let strings = try loadCatalog()
        #expect(strings["%lld subscriptions"] != nil)
        #expect(strings["%@ will be charged in %lld days."] != nil)
    }
}

@Suite("Shipped localizations")
struct ShippedLocalizationTests {
    private func bundle(_ language: String) throws -> Bundle {
        let main = Bundle(for: AppStore.self)
        let path = try #require(main.path(forResource: language, ofType: "lproj"), "\(language).lproj is not in the app")
        return try #require(Bundle(path: path))
    }

    private func string(_ key: String, _ language: String, _ arguments: CVarArg...) throws -> String {
        let format = try bundle(language).localizedString(forKey: key, value: nil, table: nil)
        return String(format: format, locale: Locale(identifier: language), arguments: arguments)
    }

    @Test func theAppAdvertisesEveryLanguage() throws {
        let advertised = Bundle(for: AppStore.self).object(forInfoDictionaryKey: "CFBundleLocalizations") as? [String]
        #expect(Set(advertised ?? []) == Set(languages + ["en"]))
    }

    @Test func everyLanguageIsInsideTheBuiltApp() throws {
        for language in languages + ["en"] { _ = try bundle(language) }
    }

    @Test func plainStringsAreTranslated() throws {
        #expect(try string("Archive", "de") == "Archiv")
        #expect(try string("Archive", "ru") == "Архив")
        #expect(try string("Archive", "fr") == "Archives")
        #expect(try string("Delete", "pl") == "Usuń")
    }

    @Test func russianPluralsFollowTheRussianRules() throws {
        #expect(try string("%lld subscriptions", "ru", 1) == "1 подписка")
        #expect(try string("%lld subscriptions", "ru", 2) == "2 подписки")
        #expect(try string("%lld subscriptions", "ru", 5) == "5 подписок")
        #expect(try string("%lld subscriptions", "ru", 21) == "21 подписка")
        #expect(try string("%lld subscriptions", "ru", 11) == "11 подписок")
    }

    @Test func polishPluralsFollowThePolishRules() throws {
        #expect(try string("%lld subscriptions", "pl", 1) == "1 subskrypcja")
        #expect(try string("%lld subscriptions", "pl", 3) == "3 subskrypcje")
        #expect(try string("%lld subscriptions", "pl", 5) == "5 subskrypcji")
        #expect(try string("%lld subscriptions", "pl", 22) == "22 subskrypcje")
    }

    @Test func englishAndGermanPlurals() throws {
        #expect(try string("%lld subscriptions", "en", 1) == "1 subscription")
        #expect(try string("%lld subscriptions", "en", 3) == "3 subscriptions")
        #expect(try string("%lld subscriptions", "de", 1) == "1 Abonnement")
        #expect(try string("in %lld days", "de", 1) == "in 1 Tag")
        #expect(try string("in %lld days", "de", 4) == "in 4 Tagen")
    }

    @Test func aSentenceWithAPriceAndADayCountIsAssembledCorrectly() throws {
        let price = NSString(string: "$5.00")
        #expect(try string("%@ will be charged in %lld days.", "en", price, 1) == "$5.00 will be charged in 1 day.")
        #expect(try string("%@ will be charged in %lld days.", "en", price, 3) == "$5.00 will be charged in 3 days.")
        #expect(try string("%@ will be charged in %lld days.", "ru", price, 3) == "$5.00 будет списано через 3 дня.")
        #expect(try string("%@ will be charged in %lld days.", "ru", price, 5) == "$5.00 будет списано через 5 дней.")
        #expect(try string("%@ will be charged in %lld days.", "it", price, 2) == "$5.00 verranno addebitati tra 2 giorni.")
    }

    @Test func notTranslatedKeysStayAsTheyAre() throws {
        #expect(try string("Renew", "ru") == "Renew")
        #expect(try string("!", "de") == "!")
    }
}
