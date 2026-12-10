import Foundation
import SwiftData

enum RenewPersistence {
    /// Creates the app's container with the current schema and migration plan.
    /// With `cloudContainer` the store mirrors itself to that iCloud container's private database.
    @MainActor
    static func makeContainer(inMemory: Bool = false, cloudContainer: String? = nil) throws -> ModelContainer {
        let schema = Schema(versionedSchema: RenewSchemaV3.self)
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: cloudContainer.map { .private($0) } ?? .none
        )
        return try ModelContainer(
            for: schema,
            migrationPlan: RenewMigrationPlan.self,
            configurations: configuration
        )
    }
}
