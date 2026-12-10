import Foundation
import SwiftData

/// Third schema: a trial end date, a note, a manage link and a catalog id on subscriptions.
/// All optional or defaulted, so V2 stores upgrade without a custom stage. Still CloudKit-compatible.
enum RenewSchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [SubscriptionRecord.self, MemberRecord.self, GroupRecord.self, ProfileRecord.self]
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
}

typealias SubscriptionRecord = RenewSchemaV3.SubscriptionRecord
typealias MemberRecord = RenewSchemaV3.MemberRecord
typealias GroupRecord = RenewSchemaV3.GroupRecord
typealias ProfileRecord = RenewSchemaV3.ProfileRecord
