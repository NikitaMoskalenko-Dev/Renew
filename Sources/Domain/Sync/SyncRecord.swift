import Foundation

/// One change in the form two devices (or a device and a server) exchange.
///
/// It deliberately knows nothing about SwiftData, CloudKit or any server: ids are our own UUIDs,
/// enums travel as plain strings, money as text, and every record carries `updatedAt` and `deletedAt`
/// so changes can be merged ("the newest write wins") and deletions can travel as tombstones.
/// Whatever transport is used later only has to move these values around.
struct SyncRecord: Codable, Hashable, Sendable, Identifiable {
    /// Bump when a field changes meaning. Records from a newer version than this app understands are skipped.
    static let currentVersion = 1

    enum Kind: String, Codable, Sendable {
        case group, member, subscription, purchase
    }

    var version: Int = SyncRecord.currentVersion
    var kind: Kind
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    /// Set when the record was deleted. The record itself stays, so the deletion reaches other devices.
    var deletedAt: Date?

    /// Exactly one of these is filled, matching `kind`.
    var group: GroupPayload?
    var member: MemberPayload?
    var subscription: SubscriptionPayload?
    var purchase: PurchasePayload?

    var isDeleted: Bool { deletedAt != nil }

    struct GroupPayload: Codable, Hashable, Sendable {
        var name: String
    }

    struct MemberPayload: Codable, Hashable, Sendable {
        var groupID: UUID?
        var name: String
        var isKid: Bool
        var role: String
    }

    struct SubscriptionPayload: Codable, Hashable, Sendable {
        var name: String
        var plan: String
        /// Locale-independent decimal text such as "22.99".
        var priceText: String
        var currency: String
        var periodKind: String
        var periodDays: Int
        var anchorDate: Date
        var category: String
        var memberID: UUID?
        var groupID: UUID?
        var status: String
        // Added later; optional so records from older builds still decode.
        var trialEndDate: Date?
        var note: String?
        var manageURL: String?
        var catalogID: String?
    }

    struct PurchasePayload: Codable, Hashable, Sendable {
        var name: String
        var app: String
        /// Locale-independent decimal text such as "4.99".
        var priceText: String
        var currency: String
        var date: Date
        var note: String
    }

    /// True when this record carries the payload its `kind` promises and this app can read its version.
    var isReadable: Bool {
        guard version <= Self.currentVersion else { return false }
        switch kind {
        case .group: return group != nil
        case .member: return member != nil
        case .subscription: return subscription != nil
        case .purchase: return purchase != nil
        }
    }
}

// MARK: - From and to the domain

private let posix = Locale(identifier: "en_US_POSIX")

extension SyncRecord {
    init(_ group: SubscriptionGroup, createdAt: Date, updatedAt: Date, deletedAt: Date? = nil) {
        self.init(
            kind: .group, id: group.id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            group: GroupPayload(name: group.name)
        )
    }

    init(_ member: Member, createdAt: Date, updatedAt: Date, deletedAt: Date? = nil) {
        self.init(
            kind: .member, id: member.id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            member: MemberPayload(groupID: member.groupID, name: member.name, isKid: member.isKid, role: member.role.rawValue)
        )
    }

    init(_ subscription: Subscription, createdAt: Date, updatedAt: Date, deletedAt: Date? = nil) {
        self.init(
            kind: .subscription, id: subscription.id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            subscription: SubscriptionPayload(
                name: subscription.name,
                plan: subscription.plan,
                priceText: (subscription.price as NSDecimalNumber).stringValue,
                currency: subscription.currency,
                periodKind: subscription.period.storageKind,
                periodDays: subscription.period.storageDays,
                anchorDate: subscription.anchorDate,
                category: subscription.category.rawValue,
                memberID: subscription.memberID,
                groupID: subscription.groupID,
                status: subscription.status.rawValue,
                trialEndDate: subscription.trialEndDate,
                note: subscription.note,
                manageURL: subscription.manageURL,
                catalogID: subscription.catalogID
            )
        )
    }

    init(_ purchase: OneTimePurchase, createdAt: Date, updatedAt: Date, deletedAt: Date? = nil) {
        self.init(
            kind: .purchase, id: purchase.id, createdAt: createdAt, updatedAt: updatedAt, deletedAt: deletedAt,
            purchase: PurchasePayload(
                name: purchase.name,
                app: purchase.app,
                priceText: (purchase.price as NSDecimalNumber).stringValue,
                currency: purchase.currency,
                date: purchase.date,
                note: purchase.note
            )
        )
    }

    var purchaseValue: OneTimePurchase? {
        purchase.map {
            OneTimePurchase(
                id: id, name: $0.name, app: $0.app,
                price: Decimal(string: $0.priceText, locale: posix) ?? 0,
                currency: $0.currency, date: $0.date, note: $0.note
            )
        }
    }

    var groupValue: SubscriptionGroup? {
        group.map { SubscriptionGroup(id: id, name: $0.name) }
    }

    var memberValue: Member? {
        member.map {
            Member(id: id, name: $0.name, isKid: $0.isKid, groupID: $0.groupID, role: GroupRole(storage: $0.role))
        }
    }

    /// Unknown values fall back to safe defaults instead of failing the whole sync.
    var subscriptionValue: Subscription? {
        subscription.map {
            Subscription(
                id: id,
                name: $0.name,
                plan: $0.plan,
                price: Decimal(string: $0.priceText, locale: posix) ?? 0,
                currency: $0.currency,
                period: BillingPeriod(storageKind: $0.periodKind, days: $0.periodDays),
                anchorDate: $0.anchorDate,
                category: SubscriptionCategory(rawValue: $0.category) ?? .other,
                memberID: $0.memberID,
                groupID: $0.groupID,
                status: SubscriptionStatus(rawValue: $0.status) ?? .active,
                trialEndDate: $0.trialEndDate,
                note: $0.note ?? "",
                manageURL: $0.manageURL ?? "",
                catalogID: $0.catalogID
            )
        }
    }

    /// Last write wins. On an exact tie a deletion beats an edit, so every device ends in the same state.
    func wins(over local: (updatedAt: Date, deletedAt: Date?)) -> Bool {
        if updatedAt != local.updatedAt { return updatedAt > local.updatedAt }
        return deletedAt != nil && local.deletedAt == nil
    }
}
