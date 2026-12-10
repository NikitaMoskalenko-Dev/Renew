import SwiftData
import SwiftUI

@main
struct RenewApp: App {
    @UIApplicationDelegateAdaptor(RenewAppDelegate.self) private var appDelegate
    @State private var store: AppStore
    @State private var notifications: NotificationCoordinator
    @State private var purchases: Purchases
    @State private var cloudSync: CloudSyncMonitor
    #if DEBUG
    @State private var dataMode: DataModeController
    #endif
    /// Held so the container (and its store) lives as long as the app; contexts do not retain it.
    private let container: ModelContainer

    init() {
        var startupError: String?
        let container: ModelContainer
        let syncSettings = SyncSettingsStore()
        let cloudContainer = syncSettings.isEnabled ? CloudSync.containerIdentifier : nil
        var syncActive = false
        do {
            if let cloudContainer, let synced = try? RenewPersistence.makeContainer(cloudContainer: cloudContainer) {
                container = synced
                syncActive = true
            } else {
                // Without iCloud (or if it cannot start) the same local store opens without sync.
                container = try RenewPersistence.makeContainer()
            }
        } catch {
            // Keep the app usable: fall back to memory and tell the user their data is not being saved.
            startupError = String(localized: "Your data could not be opened, so changes will not be saved. \(error.localizedDescription)")
            // swiftlint:disable:next force_try
            container = try! RenewPersistence.makeContainer(inMemory: true)
        }
        let repository = SwiftDataRenewRepository(container: container)
        self.container = container
        let proStatus = ProStatusStore()
        let currencySettings = CurrencySettingsStore()
        let store = AppStore(
            repository: repository, startupError: startupError, isPro: proStatus.isPro, currency: currencySettings.currency
        )
        store.onDebugProToggle = { [weak store] in
            proStatus.debugPro = $0
            store?.setPro(proStatus.isPro)
        }
        _cloudSync = State(initialValue: CloudSyncMonitor(isActive: syncActive) { [weak store] in
            guard let store, !store.isMockData else { return }
            store.reload()
        })
        _purchases = State(initialValue: Purchases(status: proStatus) { [weak store] in store?.setPro($0) })
        store.onCurrencyChange = { currencySettings.currency = $0 }
        #if DEBUG
        // Debug builds can show a mock dataset instead; the real store stays closed to it.
        let startsInMock = DataModeStore().mode == .mock
        let mock = startsInMock ? try? DataModeController.makeFilledMock() : nil
        if let mock { store.use(mock, isMock: true) }
        _dataMode = State(initialValue: DataModeController(store: store, real: repository, mock: mock))
        #endif
        _store = State(initialValue: store)
        _notifications = State(
            initialValue: NotificationCoordinator(
                store: store,
                scheduler: UserNotificationScheduler(),
                settingsStore: NotificationSettingsStore()
            )
        )
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(notifications)
                .environment(purchases)
                .environment(cloudSync)
                .task { await purchases.start() }
                .task { await cloudSync.refreshAccount() }
                .tint(Color.renew.accent)
                .onAppear { AppIconSwitcher.updateShortcuts() }
                #if DEBUG
                .environment(dataMode)
                #endif
        }
    }
}
