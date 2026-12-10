import Foundation
import Testing
@testable import Renew

@MainActor
private final class FakeScheduler: NotificationScheduler {
    var status: NotificationAuthorization
    var grantsPermission = true
    var shouldFail = false

    private(set) var requestCount = 0
    private(set) var calls: [[PlannedNotification]] = []

    init(status: NotificationAuthorization) { self.status = status }

    var lastPlan: [PlannedNotification]? { calls.last }

    func authorization() async -> NotificationAuthorization { status }

    func requestAuthorization() async -> Bool {
        requestCount += 1
        status = grantsPermission ? .authorized : .denied
        return grantsPermission
    }

    func replaceScheduled(with notifications: [PlannedNotification]) async throws {
        if shouldFail { throw CocoaError(.fileWriteUnknown) }
        calls.append(notifications)
    }
}

@MainActor
private struct Fixture {
    let store: AppStore
    let scheduler: FakeScheduler
    let settingsStore: NotificationSettingsStore
    let coordinator: NotificationCoordinator
    let now = day(2025, 5, 10)

    init(status: NotificationAuthorization, subscriptions: [Subscription] = [], settings: NotificationSettings? = nil) {
        let defaults = UserDefaults(suiteName: "renew-tests-\(UUID().uuidString)")!
        settingsStore = NotificationSettingsStore(defaults: defaults)
        if let settings { settingsStore.save(settings) }
        store = AppStore(subscriptions: subscriptions, members: [])
        scheduler = FakeScheduler(status: status)
        let now = day(2025, 5, 10)
        coordinator = NotificationCoordinator(
            store: store, scheduler: scheduler, settingsStore: settingsStore, now: { now }, calendar: utc
        )
    }
}

@MainActor
@Suite("Notification coordinator")
struct NotificationCoordinatorTests {
    private let now = day(2025, 5, 10)

    @Test func schedulesRemindersWhenAllowed() async {
        let sub = makeSubscription("Netflix", in: 10, from: now)
        let f = Fixture(status: .authorized, subscriptions: [sub])

        await f.coordinator.start()

        #expect(f.scheduler.lastPlan?.isEmpty == false)
        #expect(f.scheduler.lastPlan?.allSatisfy { $0.subscriptionID == sub.id } == true)
    }

    @Test func clearsEverythingWhenPermissionIsDenied() async {
        let f = Fixture(status: .denied, subscriptions: [makeSubscription("A", in: 10, from: now)])

        await f.coordinator.start()

        #expect(f.scheduler.lastPlan == [])
        #expect(f.coordinator.authorization == .denied)
    }

    @Test func clearsEverythingWhenRemindersAreOff() async {
        let f = Fixture(
            status: .authorized,
            subscriptions: [makeSubscription("A", in: 10, from: now)],
            settings: NotificationSettings(isEnabled: false)
        )

        await f.coordinator.start()

        #expect(f.scheduler.lastPlan == [])
    }

    @Test func doesNotAskForPermissionAtLaunch() async {
        let f = Fixture(status: .notDetermined, subscriptions: [makeSubscription("A", in: 10, from: now)])

        await f.coordinator.start()

        #expect(f.scheduler.requestCount == 0)
        #expect(f.scheduler.lastPlan == [])
    }

    @Test func asksOnceAndSchedulesAfterTheUserAllows() async {
        let f = Fixture(status: .notDetermined, subscriptions: [makeSubscription("A", in: 10, from: now)])
        await f.coordinator.start()

        await f.coordinator.requestPermissionIfNeeded()
        await f.coordinator.requestPermissionIfNeeded()

        #expect(f.scheduler.requestCount == 1)
        #expect(f.coordinator.authorization == .authorized)
        #expect(f.scheduler.lastPlan?.isEmpty == false)
    }

    @Test func staysQuietWhenTheUserRefuses() async {
        let f = Fixture(status: .notDetermined, subscriptions: [makeSubscription("A", in: 10, from: now)])
        f.scheduler.grantsPermission = false

        await f.coordinator.requestPermissionIfNeeded()

        #expect(f.coordinator.authorization == .denied)
        #expect(f.scheduler.lastPlan == [])
    }

    @Test func doesNotAskWhenRemindersAreOff() async {
        let f = Fixture(status: .notDetermined, settings: NotificationSettings(isEnabled: false))

        await f.coordinator.requestPermissionIfNeeded()

        #expect(f.scheduler.requestCount == 0)
    }

    @Test func doesNotAskAgainAfterTheAnswerWasGiven() async {
        let f = Fixture(status: .denied)
        await f.coordinator.requestPermissionIfNeeded()
        #expect(f.scheduler.requestCount == 0)
    }

    @Test func newSubscriptionsAppearInTheNextPlan() async {
        let f = Fixture(status: .authorized)
        await f.coordinator.start()
        #expect(f.scheduler.lastPlan == [])

        f.store.add(makeSubscription("Added", in: 10, from: now))
        await f.coordinator.reschedule()

        #expect(f.scheduler.lastPlan?.contains { $0.title == "Added" } == true)
    }

    @Test func pausingASubscriptionRemovesItsReminders() async {
        let sub = makeSubscription("A", in: 10, from: now)
        let f = Fixture(status: .authorized, subscriptions: [sub])
        await f.coordinator.start()
        #expect(f.scheduler.lastPlan?.isEmpty == false)

        f.store.setStatus(.paused, for: sub)
        await f.coordinator.reschedule()

        #expect(f.scheduler.lastPlan == [])
    }

    @Test func changingSettingsSavesThemAndPlansAgain() async {
        let f = Fixture(status: .authorized, subscriptions: [makeSubscription("A", in: 10, from: now)])
        await f.coordinator.start()

        await f.coordinator.update { $0.daysBefore = [7]; $0.hour = 18 }

        #expect(f.coordinator.settings.daysBefore == [7])
        #expect(f.settingsStore.load().hour == 18)
        #expect(f.scheduler.lastPlan?.first?.fireDate == utc.date(from: DateComponents(year: 2025, month: 5, day: 13, hour: 18)))
    }

    @Test func settingsAreCleanedUp() async {
        let f = Fixture(status: .authorized)

        await f.coordinator.update { $0.daysBefore = [3, 1, 3]; $0.hour = 99; $0.minute = -5 }

        #expect(f.coordinator.settings.daysBefore == [1, 3])
        #expect(f.coordinator.settings.hour == 23)
        #expect(f.coordinator.settings.minute == 0)
    }

    @Test func settingsSurviveARestart() async {
        let f = Fixture(status: .authorized)
        await f.coordinator.update { $0.daysBefore = [0, 7] }

        let restarted = NotificationCoordinator(
            store: f.store, scheduler: f.scheduler, settingsStore: f.settingsStore, now: { day(2025, 5, 10) }, calendar: utc
        )

        #expect(restarted.settings.daysBefore == [0, 7])
    }

    @Test func aFailureToScheduleIsReportedNotSwallowed() async {
        let f = Fixture(status: .authorized, subscriptions: [makeSubscription("A", in: 10, from: now)])
        f.scheduler.shouldFail = true

        await f.coordinator.start()

        #expect(f.store.lastError?.hasPrefix("Reminders could not be scheduled.") == true)
    }

    @Test func turningRemindersOnAsksForPermissionAndSchedules() async {
        let f = Fixture(
            status: .notDetermined,
            subscriptions: [makeSubscription("A", in: 10, from: now)],
            settings: NotificationSettings(isEnabled: false)
        )

        await f.coordinator.update { $0.isEnabled = true }

        #expect(f.scheduler.requestCount == 1)
        #expect(f.scheduler.lastPlan?.isEmpty == false)
    }
}

@MainActor
@Suite("Reminders screen model")
struct RemindersViewModelTests {
    private func make(status: NotificationAuthorization, settings: NotificationSettings? = nil) -> (RemindersViewModel, Fixture) {
        let f = Fixture(status: status, settings: settings)
        return (RemindersViewModel(coordinator: f.coordinator, calendar: utc), f)
    }

    @Test func offersTheStandardChoices() {
        let (vm, _) = make(status: .authorized)
        #expect(vm.options == [0, 1, 3, 7])
        #expect(vm.title(forDays: 0) == "On the day")
        #expect(vm.title(forDays: 1) == "1 day before")
        #expect(vm.title(forDays: 7) == "7 days before")
    }

    @Test func togglingADayAddsAndRemovesIt() async {
        let (vm, _) = make(status: .authorized)
        #expect(vm.isSelected(days: 3))

        await vm.toggle(days: 3)
        #expect(!vm.isSelected(days: 3))

        await vm.toggle(days: 7)
        #expect(vm.isSelected(days: 7))
    }

    @Test func timeChangesAreStored() async {
        let (vm, f) = make(status: .authorized)

        await vm.setTime(utc.date(from: DateComponents(year: 2025, month: 1, day: 1, hour: 7, minute: 45))!)

        #expect(f.coordinator.settings.hour == 7)
        #expect(f.coordinator.settings.minute == 45)
        #expect(utc.dateComponents([.hour, .minute], from: vm.reminderTime).hour == 7)
    }

    @Test func turningOffHidesTheMessages() async {
        let (vm, _) = make(status: .denied)
        await vm.setEnabled(false)
        #expect(!vm.isEnabled)
        #expect(vm.statusMessage == nil)
        #expect(!vm.showsOpenSettings)
    }

    @Test func explainsADeniedPermissionAndOffersSettings() async {
        let (vm, f) = make(status: .denied)
        await f.coordinator.start()

        #expect(vm.statusMessage?.contains("turned off") == true)
        #expect(vm.showsOpenSettings)
    }

    @Test func saysWhenThePermissionWillBeAsked() async {
        let (vm, f) = make(status: .notDetermined)
        await f.coordinator.start()

        #expect(vm.statusMessage?.contains("first subscription") == true)
        #expect(!vm.showsOpenSettings)
    }

    @Test func warnsWhenNoDayIsChosen() async {
        let (vm, f) = make(status: .authorized)
        await f.coordinator.start()

        await vm.toggle(days: 3)
        await vm.toggle(days: 1)

        #expect(vm.statusMessage?.contains("at least one") == true)
    }

    @Test func noMessageWhenEverythingIsFine() async {
        let (vm, f) = make(status: .authorized)
        await f.coordinator.start()
        #expect(vm.statusMessage == nil)
    }
}
