import CloudKit
import CoreData
import Foundation
import Observation

/// Whether the user wants iCloud sync. Read once at launch, because the store is opened with or without it.
struct SyncSettingsStore {
    private let defaults: UserDefaults
    private let key = "renew.iCloudSync"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// On by default: data follows the user to their other devices.
    var isEnabled: Bool {
        get { defaults.object(forKey: key) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: key) }
    }
}

enum CloudSync {
    /// The CloudKit container from Info.plist (`RenewCloudContainer`), filled by Tuist from the bundle id.
    static var containerIdentifier: String? {
        Bundle.main.object(forInfoDictionaryKey: "RenewCloudContainer") as? String
    }
}

/// Shows what sync is doing: the iCloud account, the last finished sync and the last error.
/// Also reloads the store when another device's changes arrive.
@MainActor
@Observable
final class CloudSyncMonitor {
    enum Account: Equatable { case unknown, available, noAccount, restricted, temporarilyUnavailable }

    /// Whether this launch opened the store with iCloud; a changed setting applies at the next launch.
    let isActive: Bool
    private(set) var account: Account = .unknown
    private(set) var lastSync: Date?
    private(set) var lastError: String?
    private(set) var isSyncing = false

    @ObservationIgnored private var observers: [NSObjectProtocol] = []
    @ObservationIgnored private var reloadTask: Task<Void, Never>?
    @ObservationIgnored private let onRemoteChange: @MainActor () -> Void

    init(isActive: Bool, onRemoteChange: @escaping @MainActor () -> Void) {
        self.isActive = isActive
        self.onRemoteChange = onRemoteChange
        guard isActive else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSPersistentCloudKitContainer.eventChangedNotification, object: nil, queue: .main
        ) { [weak self] note in
            let event = note.userInfo?[NSPersistentCloudKitContainer.eventNotificationUserInfoKey] as? NSPersistentCloudKitContainer.Event
            let finished = event?.endDate != nil
            let succeeded = event?.succeeded ?? false
            let error = event?.error?.localizedDescription
            MainActor.assumeIsolated { self?.record(finished: finished, succeeded: succeeded, error: error) }
        })
        observers.append(center.addObserver(forName: .NSPersistentStoreRemoteChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleReload() }
        })
        observers.append(center.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { _ = Task { await self?.refreshAccount() } }
        })
    }

    /// Sync is on and the iCloud account can be used.
    var isWorking: Bool { isActive && account == .available }

    func refreshAccount() async {
        guard let id = CloudSync.containerIdentifier else { return }
        let status = try? await CKContainer(identifier: id).accountStatus()
        account = switch status {
        case .available: .available
        case .noAccount: .noAccount
        case .restricted: .restricted
        case .temporarilyUnavailable: .temporarilyUnavailable
        default: .unknown
        }
    }

    private func record(finished: Bool, succeeded: Bool, error: String?) {
        isSyncing = !finished
        guard finished else { return }
        if succeeded {
            lastSync = .now
            lastError = nil
        } else if let error {
            lastError = error
        }
    }

    /// Remote changes come in bursts; reload once they settle.
    private func scheduleReload() {
        reloadTask?.cancel()
        reloadTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.onRemoteChange()
        }
    }
}
