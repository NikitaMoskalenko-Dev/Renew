import Foundation

enum SubscriptionCategory: String, CaseIterable, Identifiable, Sendable {
    case video, music, cloud, software, games, news, fitness, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .video: String(localized: "Video")
        case .music: String(localized: "Music")
        case .cloud: String(localized: "Cloud")
        case .software: String(localized: "Software")
        case .games: String(localized: "Games")
        case .news: String(localized: "News")
        case .fitness: String(localized: "Fitness")
        case .other: String(localized: "Other")
        }
    }
}

enum SubscriptionStatus: String, Sendable {
    case active, paused, cancelled

    var title: String {
        switch self {
        case .active: String(localized: "Active")
        case .paused: String(localized: "Paused")
        case .cancelled: String(localized: "Cancelled")
        }
    }
}

/// A person in a group. `id` is our own identifier for that person and never changes; whatever account
/// ends up behind it (an iCloud user, a server user) is only an attribute of it.
struct Member: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var isKid: Bool
    /// The group this person belongs to. Members from before groups existed have none and are not shown.
    var groupID: SubscriptionGroup.ID?
    var role: GroupRole

    init(
        id: UUID = UUID(), name: String, isKid: Bool = false,
        groupID: SubscriptionGroup.ID? = nil, role: GroupRole = .editor
    ) {
        self.id = id
        self.name = name
        self.isKid = isKid
        self.groupID = groupID
        self.role = role
    }

    var initial: String { String(name.prefix(1)).uppercased() }
}

struct Subscription: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var plan: String
    var price: Decimal
    var currency: String
    var period: BillingPeriod
    /// First (or any known) charge date. Later charges are derived from it.
    var anchorDate: Date
    var category: SubscriptionCategory
    /// Who pays. Only meaningful inside a group.
    var memberID: Member.ID?
    /// The group that can see this subscription. `nil` means it is private to this device.
    var groupID: SubscriptionGroup.ID?
    var status: SubscriptionStatus
    /// Last day of a free trial; the first paid charge comes after it.
    var trialEndDate: Date?
    var note: String
    /// Where to manage or cancel it. Empty means "use the catalog or App Store link".
    var manageURL: String
    /// The catalog service it was created from, if any.
    var catalogID: String?

    init(
        id: UUID = UUID(),
        name: String,
        plan: String = "",
        price: Decimal,
        currency: String = "USD",
        period: BillingPeriod = .monthly,
        anchorDate: Date,
        category: SubscriptionCategory = .other,
        memberID: Member.ID? = nil,
        groupID: SubscriptionGroup.ID? = nil,
        status: SubscriptionStatus = .active,
        trialEndDate: Date? = nil,
        note: String = "",
        manageURL: String = "",
        catalogID: String? = nil
    ) {
        self.id = id
        self.name = name
        self.plan = plan
        self.price = price
        self.currency = currency
        self.period = period
        self.anchorDate = anchorDate
        self.category = category
        self.memberID = memberID
        self.groupID = groupID
        self.status = status
        self.trialEndDate = trialEndDate
        self.note = note
        self.manageURL = manageURL
        self.catalogID = catalogID
    }

    /// True while the trial has not ended by the start of `day`.
    func isInTrial(on day: Date, calendar: Calendar = .current) -> Bool {
        guard let trialEndDate else { return false }
        return calendar.startOfDay(for: trialEndDate) >= calendar.startOfDay(for: day)
    }

    var initial: String { String(name.prefix(1)).uppercased() }

    /// First charge on or after the start of `day`.
    func nextCharge(onOrAfter day: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: day)
        var n = max(0, period.estimatedPeriods(from: anchorDate, to: start, calendar: calendar) - 1)
        var candidate = period.date(from: anchorDate, advancedBy: n, calendar: calendar)
        while calendar.startOfDay(for: candidate) < start, n < 100_000 {
            n += 1
            candidate = period.date(from: anchorDate, advancedBy: n, calendar: calendar)
        }
        return candidate
    }

    /// The next `count` charges on or after the start of `day`, in order.
    func upcomingCharges(count: Int, onOrAfter day: Date, calendar: Calendar = .current) -> [Date] {
        guard count > 0 else { return [] }
        let start = calendar.startOfDay(for: day)
        var n = max(0, period.estimatedPeriods(from: anchorDate, to: start, calendar: calendar) - 1)
        var charges: [Date] = []
        var steps = 0
        while charges.count < count, steps < 100_000 {
            let candidate = period.date(from: anchorDate, advancedBy: n, calendar: calendar)
            if calendar.startOfDay(for: candidate) >= start { charges.append(candidate) }
            n += 1
            steps += 1
        }
        return charges
    }
}
