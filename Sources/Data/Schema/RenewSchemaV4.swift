import Foundation
import SwiftData

/// Fourth schema: one-time purchases (in-app purchases and other things paid once) get their own table.
/// The other tables are unchanged, so V3 stores upgrade without a custom stage. Still CloudKit-compatible.
enum RenewSchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(4, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [SubscriptionRecord.self, MemberRecord.self, GroupRecord.self, ProfileRecord.self, PurchaseRecord.self]
    }

    @Model
    final class SubscriptionRecord {
        var id: UUID = UUID()
        var name: String = ""
        var plan: String = ""
        /// Locale-independent decimal text, for example "22.99".
        var priceText: String = "0"
        var currency: String = "USD"
        var periodKind: String = "monthly"
        var periodDays: Int = 0
        var anchorDate: Date = Date(timeIntervalSince1970: 0)
        var categoryRaw: String = "other"
        var memberID: UUID?
        var groupID: UUID?
        var statusRaw: String = "active"
        var trialEndDate: Date?
        var note: String = ""
        var manageURL: String = ""
        var catalogID: String?
        /// Keeps list order stable (the order subscriptions were added in).
        var createdAt: Date = Date(timeIntervalSince1970: 0)
        var updatedAt: Date = Date(timeIntervalSince1970: 0)
        var deletedAt: Date?

        init() {}
    }

    @Model
    final class MemberRecord {
        var id: UUID = UUID()
        var name: String = ""
        var isKid: Bool = false
        var groupID: UUID?
        var roleRaw: String = "editor"
        var createdAt: Date = Date(timeIntervalSince1970: 0)
        var updatedAt: Date = Date(timeIntervalSince1970: 0)
        var deletedAt: Date?

        init() {}
    }

    @Model
    final class GroupRecord {
        var id: UUID = UUID()
        var name: String = ""
        var createdAt: Date = Date(timeIntervalSince1970: 0)
        var updatedAt: Date = Date(timeIntervalSince1970: 0)
        var deletedAt: Date?

        init() {}
    }

    /// Single-row table for the local profile.
    @Model
    final class ProfileRecord {
        var displayName: String = "Me"

        init() {}
    }

    @Model
    final class PurchaseRecord {
        var id: UUID = UUID()
        var name: String = ""
        var app: String = ""
        /// Locale-independent decimal text, for example "4.99".
        var priceText: String = "0"
        var currency: String = "USD"
        var date: Date = Date(timeIntervalSince1970: 0)
        var note: String = ""
        var createdAt: Date = Date(timeIntervalSince1970: 0)
        var updatedAt: Date = Date(timeIntervalSince1970: 0)
        var deletedAt: Date?

        init() {}
    }
}

typealias SubscriptionRecord = RenewSchemaV4.SubscriptionRecord
typealias MemberRecord = RenewSchemaV4.MemberRecord
typealias GroupRecord = RenewSchemaV4.GroupRecord
typealias ProfileRecord = RenewSchemaV4.ProfileRecord
typealias PurchaseRecord = RenewSchemaV4.PurchaseRecord
