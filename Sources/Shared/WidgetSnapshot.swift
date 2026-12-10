import Foundation

/// What the widgets show, written by the app whenever its data changes. Texts are formatted by the app,
/// so the widget never needs the database.
struct WidgetSnapshot: Codable, Equatable, Sendable {
    struct Charge: Codable, Equatable, Sendable, Identifiable {
        var id: String
        var name: String
        var category: String
        var priceText: String
        var date: Date
        var endsTrial: Bool

        var initial: String { String(name.prefix(1)).uppercased() }
        var subscriptionCategory: SubscriptionCategory { SubscriptionCategory(rawValue: category) ?? .other }
    }

    var generatedAt: Date
    /// Widgets are part of Pro; without it the widget explains that instead.
    var isPro: Bool
    var monthlyTotalText: String
    var activeCount: Int
    /// Free-plan places left; nil with Pro. The share extension reads it to warn before saving.
    var freeSlotsLeft: Int? = nil
    /// Charges of the next weeks, earliest first.
    var charges: [Charge]

    static let fileName = "widget-snapshot.json"

    static var file: JSONFile<WidgetSnapshot>? {
        AppGroup.file(fileName).map(JSONFile.init)
    }

    /// Charges on or after the start of `day`.
    func charges(from day: Date, calendar: Calendar = .current) -> [Charge] {
        let start = calendar.startOfDay(for: day)
        return charges.filter { $0.date >= start }
    }

    static let preview = WidgetSnapshot(
        generatedAt: .now, isPro: true, monthlyTotalText: "$64.95", activeCount: 6,
        charges: [
            Charge(id: "1", name: "Netflix", category: "video", priceText: "$17.99", date: .now.addingTimeInterval(86_400), endsTrial: false),
            Charge(id: "2", name: "Spotify", category: "music", priceText: "$11.99", date: .now.addingTimeInterval(4 * 86_400), endsTrial: false),
            Charge(id: "3", name: "iCloud+", category: "cloud", priceText: "$2.99", date: .now.addingTimeInterval(9 * 86_400), endsTrial: false),
        ]
    )
}
