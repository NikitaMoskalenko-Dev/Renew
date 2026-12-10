import Foundation

/// A popular service the user can pick instead of typing everything. Loaded from `catalog.json`.
struct CatalogService: Identifiable, Hashable, Sendable, Decodable {
    struct Plan: Hashable, Sendable, Decodable {
        let name: String
        let period: String
        /// Price per currency code, as locale-independent text.
        let prices: [String: String]

        var billingPeriod: BillingPeriod { BillingPeriod(storageKind: period, days: 0) }

        func price(in currency: String) -> Decimal? {
            prices[currency].flatMap { Decimal(string: $0, locale: Locale(identifier: "en_US_POSIX")) }
        }
    }

    let id: String
    let name: String
    let category: SubscriptionCategory
    /// Lowercased names used to match typed or imported names.
    let aliases: [String]
    let manageURL: URL?
    let plans: [Plan]

    private enum CodingKeys: String, CodingKey {
        case id, name, category, aliases, manageURL, plans
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        category = SubscriptionCategory(rawValue: try container.decode(String.self, forKey: .category)) ?? .other
        aliases = try container.decodeIfPresent([String].self, forKey: .aliases) ?? []
        manageURL = try container.decodeIfPresent(String.self, forKey: .manageURL).flatMap(URL.init(string:))
        plans = try container.decodeIfPresent([Plan].self, forKey: .plans) ?? []
    }

    init(id: String, name: String, category: SubscriptionCategory, aliases: [String] = [], manageURL: URL? = nil, plans: [Plan] = []) {
        self.id = id
        self.name = name
        self.category = category
        self.aliases = aliases
        self.manageURL = manageURL
        self.plans = plans
    }

    /// Whether `text` names this service: equal to an alias, or containing one as a whole word.
    func matches(_ text: String) -> Bool {
        let lowered = text.lowercased()
        return aliases.contains { alias in
            lowered == alias || lowered.range(of: "\\b\(NSRegularExpression.escapedPattern(for: alias))\\b", options: .regularExpression) != nil
        }
    }
}

struct ServiceCatalog: Sendable {
    let services: [CatalogService]

    static let empty = ServiceCatalog(services: [])

    /// The catalog shipped with the app. Empty if the file is missing or broken, so adding still works.
    static let bundled: ServiceCatalog = {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return .empty }
        return (try? decode(data)) ?? .empty
    }()

    static func decode(_ data: Data) throws -> ServiceCatalog {
        struct File: Decodable { let services: [CatalogService] }
        return ServiceCatalog(services: try JSONDecoder().decode(File.self, from: data).services)
    }

    func service(id: String?) -> CatalogService? {
        guard let id else { return nil }
        return services.first { $0.id == id }
    }

    /// The service a name refers to, preferring the longest alias so "Apple TV" does not match "Apple One".
    func service(matching name: String) -> CatalogService? {
        services
            .filter { $0.matches(name) }
            .max { ($0.aliases.map(\.count).max() ?? 0) < ($1.aliases.map(\.count).max() ?? 0) }
    }

    /// The services of one category, alphabetical.
    func services(in category: SubscriptionCategory) -> [CatalogService] {
        search("").filter { $0.category == category }
    }

    /// Search by name or alias, alphabetical.
    func search(_ query: String) -> [CatalogService] {
        let trimmed = query.trimmingCharacters(in: .whitespaces).lowercased()
        let found = trimmed.isEmpty ? services : services.filter { service in
            service.name.lowercased().contains(trimmed) || service.aliases.contains { $0.contains(trimmed) }
        }
        return found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
