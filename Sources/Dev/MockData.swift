#if DEBUG
import Foundation

/// A complete demo dataset: private subscriptions, two groups with people of every kind, every status,
/// category and billing period. Dates are relative to "today", so the lists always look current.
/// Identifiers are fixed, so resetting gives back exactly the same records.
enum MockData {
    static let profileName = "Alex"

    private static func id(_ n: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", n))!
    }

    static let family = SubscriptionGroup(id: id(1), name: "Family")
    static let flat = SubscriptionGroup(id: id(2), name: "Flat")

    static let alexInFamily = Member(id: id(11), name: profileName, groupID: family.id, role: .owner)
    static let anna = Member(id: id(12), name: "Anna", groupID: family.id)
    static let misha = Member(id: id(13), name: "Misha", isKid: true, groupID: family.id)
    static let lena = Member(id: id(14), name: "Lena", groupID: family.id)
    static let alexInFlat = Member(id: id(15), name: profileName, groupID: flat.id, role: .owner)
    static let sam = Member(id: id(16), name: "Sam", groupID: flat.id)
    static let kim = Member(id: id(17), name: "Kim", groupID: flat.id, role: .viewer)

    static let groups = [family, flat]
    static let members = [alexInFamily, anna, misha, lena, alexInFlat, sam, kim]

    /// Charge dates are `days` from today at noon, so nothing shifts with the time zone.
    static func subscriptions(now: Date = .now, calendar: Calendar = .current) -> [Subscription] {
        func date(_ days: Int) -> Date {
            let start = calendar.startOfDay(for: now)
            let day = calendar.date(byAdding: .day, value: days, to: start) ?? start
            return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        }
        func make(
            _ n: Int, _ name: String, _ plan: String, _ price: String, _ category: SubscriptionCategory,
            in days: Int, period: BillingPeriod = .monthly, group: SubscriptionGroup? = nil, payer: Member? = nil,
            status: SubscriptionStatus = .active
        ) -> Subscription {
            Subscription(
                id: id(100 + n), name: name, plan: plan,
                price: Decimal(string: price, locale: Locale(identifier: "en_US_POSIX")) ?? 0,
                period: period, anchorDate: date(days), category: category,
                memberID: payer?.id, groupID: group?.id, status: status
            )
        }
        return [
            // Private
            make(1, "iCloud+", "200 GB", "2.99", .cloud, in: 6),
            make(2, "Adobe Creative Cloud", "Single app", "59.99", .software, in: 19),
            make(3, "Strava", "Premium", "79.99", .fitness, in: 40, period: .yearly),
            // Started 20 days ago, so the next charge has to be worked out from the anchor.
            make(4, "Notion", "Plus", "10.00", .software, in: -20),
            make(5, "Calm", "Premium", "69.99", .fitness, in: 60, period: .yearly, status: .paused),
            make(6, "Hulu", "With ads", "9.99", .video, in: 15, status: .cancelled),
            make(7, "Fitbod", "Weekly", "4.99", .fitness, in: 2, period: .weekly),
            // Family
            make(8, "Netflix", "Premium", "22.99", .video, in: 1, group: family, payer: anna),
            make(9, "Spotify", "Family", "17.99", .music, in: 4, group: family, payer: alexInFamily),
            make(10, "Disney+", "Standard", "8.99", .video, in: 9, group: family, payer: alexInFamily),
            make(11, "Xbox Game Pass", "Ultimate", "14.99", .games, in: 21, group: family, payer: anna),
            make(12, "The New York Times", "Digital", "4.00", .news, in: 25, group: family, payer: lena),
            make(13, "Duolingo", "Super", "83.99", .other, in: 90, period: .yearly, group: family, payer: alexInFamily),
            // Flat
            make(14, "Max", "Standard", "10.99", .video, in: 12, group: flat, payer: kim),
            make(15, "Meal kit", "Weekly box", "39.00", .other, in: 3, period: .everyDays(14), group: flat, payer: kim),
            make(16, "Sky Sports", "Quarterly", "49.00", .video, in: 30, period: .quarterly, group: flat, payer: alexInFlat),
            make(17, "Apple Music", "Student", "5.99", .music, in: 8, group: flat, payer: sam),
            make(18, "Gym", "Standard", "25.00", .fitness, in: 5, group: flat, payer: sam, status: .paused),
        ]
    }

    /// One-time purchases over the last few months, in two currencies.
    static func purchases(now: Date = .now, calendar: Calendar = .current) -> [OneTimePurchase] {
        func date(_ daysAgo: Int) -> Date {
            let start = calendar.startOfDay(for: now)
            let day = calendar.date(byAdding: .day, value: -daysAgo, to: start) ?? start
            return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        }
        func make(_ n: Int, _ name: String, _ app: String, _ price: String, _ currency: String = "USD", daysAgo: Int, note: String = "") -> OneTimePurchase {
            OneTimePurchase(
                id: id(200 + n), name: name, app: app,
                price: Decimal(string: price, locale: Locale(identifier: "en_US_POSIX")) ?? 0,
                currency: currency, date: date(daysAgo), note: note
            )
        }
        return [
            make(1, "500 gems", "Clash Royale", "4.99", daysAgo: 0),
            make(2, "Lifetime unlock", "Halide", "59.99", daysAgo: 3),
            make(3, "Sticker pack", "Telegram", "1.99", daysAgo: 9),
            make(4, "Season pass", "Genshin Impact", "9.99", daysAgo: 35, note: "Bought for Misha"),
            make(5, "Remove ads", "Sudoku", "2.99", "EUR", daysAgo: 41),
            make(6, "Pro version", "Things 3", "9.99", daysAgo: 80),
        ]
    }

    /// Fills an empty repository with the whole dataset.
    @MainActor
    static func populate(_ repository: any RenewRepository, now: Date = .now, calendar: Calendar = .current) throws {
        try repository.save(UserProfile(displayName: profileName))
        for group in groups { try repository.upsert(group) }
        for member in members { try repository.upsert(member) }
        for subscription in subscriptions(now: now, calendar: calendar) { try repository.upsert(subscription) }
        for purchase in purchases(now: now, calendar: calendar) { try repository.upsert(purchase) }
    }
}
#endif
