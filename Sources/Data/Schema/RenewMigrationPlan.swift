import Foundation
import SwiftData

/// Add each new `RenewSchemaVn` to `schemas` and describe how to get there in `stages`.
enum RenewMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [RenewSchemaV1.self, RenewSchemaV2.self, RenewSchemaV3.self, RenewSchemaV4.self]
    }

    static var stages: [MigrationStage] {
        [v1ToV2, v2ToV3, v3ToV4]
    }

    /// V2 only adds optional or defaulted properties, so the store upgrades itself. Afterwards, rows written
    /// before `updatedAt` existed get their creation time, so they are not treated as older than everything.
    private static var v1ToV2: MigrationStage {
        .custom(
            fromVersion: RenewSchemaV1.self,
            toVersion: RenewSchemaV2.self,
            willMigrate: nil,
            didMigrate: { context in
                let never = Date(timeIntervalSince1970: 0)
                for record in try context.fetch(FetchDescriptor<RenewSchemaV2.SubscriptionRecord>()) where record.updatedAt == never {
                    record.updatedAt = record.createdAt
                }
                for record in try context.fetch(FetchDescriptor<RenewSchemaV2.MemberRecord>()) where record.updatedAt == never {
                    record.updatedAt = record.createdAt
                }
                try context.save()
            }
        )
    }

    /// V3 only adds optional or defaulted subscription fields.
    private static var v2ToV3: MigrationStage {
        .lightweight(fromVersion: RenewSchemaV2.self, toVersion: RenewSchemaV3.self)
    }

    /// V4 only adds the purchases table.
    private static var v3ToV4: MigrationStage {
        .lightweight(fromVersion: RenewSchemaV3.self, toVersion: RenewSchemaV4.self)
    }
}
