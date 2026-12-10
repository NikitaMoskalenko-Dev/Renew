import Foundation
import SwiftData

/// Second schema: groups, a group and a role on members, a group on subscriptions, and `updatedAt` / `deletedAt`
/// on everything that can be shared, so changes can be merged and deletions can be sent as tombstones.
/// Still CloudKit-compatible: every property has a default, nothing is unique, there are no relationships.
/// V1 stores migrate with `RenewMigrationPlan`; the new properties are all optional or defaulted.
enum RenewSchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }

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
