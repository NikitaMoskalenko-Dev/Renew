import CoreData
import Foundation
import Testing
@testable import Renew

@MainActor
struct CloudSyncTests {
    @Test func syncIsOnUntilTheUserTurnsItOff() {
        let defaults = UserDefaults(suiteName: "sync-\(UUID().uuidString)")!
        let settings = SyncSettingsStore(defaults: defaults)
        #expect(settings.isEnabled)
        settings.isEnabled = false
        #expect(!SyncSettingsStore(defaults: defaults).isEnabled)
    }

    @Test func theAppKnowsItsCloudContainer() {
        // Builds signed by a free team have no iCloud (`iCloudSync` in Project.swift), so no container either.
        if Bundle.main.object(forInfoDictionaryKey: "RenewCloudSync") as? Bool == false {
            #expect(CloudSync.containerIdentifier == nil)
        } else {
            #expect(CloudSync.containerIdentifier?.hasPrefix("iCloud.") == true)
        }
    }

    @Test func remoteChangesReloadOnceAfterABurst() async throws {
        var reloads = 0
        let monitor = CloudSyncMonitor(isActive: true) { reloads += 1 }
        for _ in 0..<3 {
            NotificationCenter.default.post(name: .NSPersistentStoreRemoteChange, object: nil)
        }
        try await Task.sleep(for: .milliseconds(900))
        #expect(reloads == 1)
        _ = monitor
    }

    @Test func anInactiveMonitorIgnoresRemoteChanges() async throws {
        var reloads = 0
        let monitor = CloudSyncMonitor(isActive: false) { reloads += 1 }
        NotificationCenter.default.post(name: .NSPersistentStoreRemoteChange, object: nil)
        try await Task.sleep(for: .milliseconds(600))
        #expect(reloads == 0)
        _ = monitor
    }
}
