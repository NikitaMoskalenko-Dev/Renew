import Foundation
import SwiftData

/// First persisted schema. Written to be CloudKit-compatible from day one:
/// every property has a default value, there are no `unique` attributes and no relationships
/// (members are referenced by id). Money is stored as text because SQLite keeps `Decimal` as a
/// floating-point number, which would lose exactness.
enum RenewSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [SubscriptionRecord.self, MemberRecord.self, ProfileRecord.self]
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
        var statusRaw: String = "active"
        /// Keeps list order stable (the order subscriptions were added in).
        var createdAt: Date = Date(timeIntervalSince1970: 0)

        init() {}
    }

    @Model
    final class MemberRecord {
        var id: UUID = UUID()
        var name: String = ""
        var isKid: Bool = false
        var createdAt: Date = Date(timeIntervalSince1970: 0)

        init() {}
    }

    /// Single-row table for the local profile.
    @Model
    final class ProfileRecord {
        var displayName: String = "Me"

        init() {}
    }
}
