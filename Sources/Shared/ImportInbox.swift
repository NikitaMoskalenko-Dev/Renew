import Foundation

/// A subscription the share extension prepared. The app adds it the next time it becomes active.
struct PendingSubscription: Codable, Equatable, Sendable, Identifiable {
    var id = UUID()
    var name: String
    var plan: String = ""
    /// Locale-independent decimal text such as "9.99".
    var priceText: String
    var currency: String
    var periodKind: String
    var periodDays: Int = 0
    var nextCharge: Date
    var category: String
    var catalogID: String?
    var note: String = ""

    init(
        name: String, plan: String = "", price: Decimal, currency: String, period: BillingPeriod,
        nextCharge: Date, category: SubscriptionCategory, catalogID: String? = nil, note: String = ""
    ) {
        self.name = name
        self.plan = plan
        self.priceText = (price as NSDecimalNumber).stringValue
        self.currency = currency
        self.periodKind = period.storageKind
        self.periodDays = period.storageDays
        self.nextCharge = nextCharge
        self.category = category.rawValue
        self.catalogID = catalogID
        self.note = note
    }

    var subscription: Subscription {
        Subscription(
            id: id,
            name: name,
            plan: plan,
            price: Decimal(string: priceText, locale: Locale(identifier: "en_US_POSIX")) ?? 0,
            currency: currency,
            period: BillingPeriod(storageKind: periodKind, days: periodDays),
            anchorDate: nextCharge,
            category: SubscriptionCategory(rawValue: category) ?? .other,
            note: note,
            catalogID: catalogID
        )
    }
}

/// A JSON file in the App Group: the extension appends, the app takes everything out.
struct ImportInbox {
    let file: JSONFile<[PendingSubscription]>

    static var shared: ImportInbox? {
        AppGroup.file("import-inbox.json").map { ImportInbox(file: JSONFile(url: $0)) }
    }

    func append(_ item: PendingSubscription) throws {
        try file.write((file.read() ?? []) + [item])
    }

    /// Everything waiting, oldest first; the inbox is empty afterwards.
    func takeAll() -> [PendingSubscription] {
        let items = file.read() ?? []
        if !items.isEmpty { file.remove() }
        return items
    }
}
