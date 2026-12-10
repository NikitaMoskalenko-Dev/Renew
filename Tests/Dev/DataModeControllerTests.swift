#if DEBUG
import Foundation
import Testing
@testable import Renew

@MainActor
private final class RecordingScheduler: NotificationScheduler {
    var status: NotificationAuthorization = .authorized
    private(set) var lastPlan: [PlannedNotification]?
    func authorization() async -> NotificationAuthorization { status }
    func requestAuthorization() async -> Bool { true }
    func replaceScheduled(with notifications: [PlannedNotification]) async throws { lastPlan = notifications }
}

private struct MockFailure: LocalizedError {
    var errorDescription: String? { "no memory" }
}

@MainActor
@Suite("Switching between real and mock data")
struct DataModeControllerTests {
    private let now = day(2025, 5, 10)

    private struct Setup {
        let controller: DataModeController
        let store: AppStore
        let real: InMemoryRenewRepository
        let modeStore: DataModeStore
    }

    private func make(startInMock: Bool = false, failingMock: Bool = false) throws -> Setup {
        let real = InMemoryRenewRepository(subscriptions: [
            Subscription(name: "My real Netflix", price: 15, anchorDate: day(2025, 6, 1)),
        ])
        let modeStore = DataModeStore(defaults: UserDefaults(suiteName: "renew-mode-\(UUID().uuidString)")!)
        let makeMock: () throws -> any RenewRepository = {
            if failingMock { throw MockFailure() }
            let mock = InMemoryRenewRepository()
            try MockData.populate(mock, now: day(2025, 5, 10), calendar: utc)
            return mock
        }
        let mock = startInMock ? try makeMock() : nil
        let store = AppStore(repository: mock ?? real, isPro: true)
        if let mock { store.use(mock, isMock: true) }
        let controller = DataModeController(store: store, real: real, mock: mock, makeMock: makeMock, modeStore: modeStore)
        return Setup(controller: controller, store: store, real: real, modeStore: modeStore)
    }

    @Test func startsWithRealData() throws {
        let s = try make()
        #expect(s.controller.mode == .real)
        #expect(!s.store.isMockData)
        #expect(s.store.subscriptions.map(\.name) == ["My real Netflix"])
    }

    @Test func switchingToMockShowsTheWholeDatasetAndMarksTheStore() throws {
        let s = try make()

        s.controller.switchTo(.mock)

        #expect(s.controller.mode == .mock)
        #expect(s.store.isMockData)
        #expect(s.store.subscriptions.count == 18)
        #expect(s.store.groups.count == 2)
        #expect(s.store.profile.displayName == "Alex")
        #expect(!s.store.subscriptions.contains { $0.name == "My real Netflix" })
    }

    @Test func realDataIsNeverTouchedByMock() throws {
        let s = try make()
        s.controller.switchTo(.mock)

        s.store.add(Subscription(name: "Only in mock", price: 1, anchorDate: now))
        s.store.delete(try #require(s.store.subscriptions.first { $0.name == "Netflix" }))
        s.store.createGroup(named: "Extra")

        #expect(try s.real.subscriptions().map(\.name) == ["My real Netflix"])
        #expect(try s.real.groups().isEmpty)
        s.controller.switchTo(.real)
        #expect(s.store.subscriptions.map(\.name) == ["My real Netflix"])
        #expect(!s.store.isMockData)
    }

    @Test func realEditsMadeBeforeSwitchingSurvive() throws {
        let s = try make()
        s.store.add(Subscription(name: "Added for real", price: 5, anchorDate: now))

        s.controller.switchTo(.mock)
        s.controller.switchTo(.real)

        #expect(s.store.subscriptions.map(\.name) == ["My real Netflix", "Added for real"])
    }

    @Test func mockEditsSurviveSwitchingBackAndForth() throws {
        let s = try make()
        s.controller.switchTo(.mock)
        s.store.add(Subscription(name: "Mock extra", price: 1, anchorDate: now))

        s.controller.switchTo(.real)
        s.controller.switchTo(.mock)

        #expect(s.store.subscriptions.count == 19)
        #expect(s.store.subscriptions.contains { $0.name == "Mock extra" })
    }

    @Test func resetBringsTheOriginalDatasetBack() throws {
        let s = try make()
        s.controller.switchTo(.mock)
        s.store.add(Subscription(name: "Mock extra", price: 1, anchorDate: now))
        s.store.delete(try #require(s.store.subscriptions.first { $0.name == "Netflix" }))

        s.controller.resetMock()

        #expect(s.store.subscriptions.count == 18)
        #expect(!s.store.subscriptions.contains { $0.name == "Mock extra" })
        #expect(s.store.subscriptions.contains { $0.name == "Netflix" })
        #expect(s.store.isMockData)
    }

    @Test func resetDoesNothingInRealMode() throws {
        let s = try make()
        s.controller.resetMock()
        #expect(s.store.subscriptions.map(\.name) == ["My real Netflix"])
    }

    @Test func theChosenModeIsRemembered() throws {
        let s = try make()
        #expect(s.modeStore.mode == .real)

        s.controller.switchTo(.mock)
        #expect(s.modeStore.mode == .mock)

        s.controller.switchTo(.real)
        #expect(s.modeStore.mode == .real)
    }

    @Test func theAppCanStartInMockMode() throws {
        let s = try make(startInMock: true)
        #expect(s.controller.mode == .mock)
        #expect(s.store.isMockData)
        #expect(s.store.subscriptions.count == 18)

        s.controller.switchTo(.real)
        #expect(s.store.subscriptions.map(\.name) == ["My real Netflix"])
    }

    @Test func aFailureToBuildMockLeavesTheRealDataShown() throws {
        let s = try make(failingMock: true)

        s.controller.switchTo(.mock)

        #expect(s.controller.mode == .real)
        #expect(!s.store.isMockData)
        #expect(s.store.subscriptions.map(\.name) == ["My real Netflix"])
        #expect(s.store.lastError == "no memory")
        #expect(s.modeStore.mode == .real)
    }

    @Test func switchingToTheSameModeChangesNothing() throws {
        let s = try make()
        s.controller.switchTo(.real)
        #expect(s.store.subscriptions.map(\.name) == ["My real Netflix"])
    }

    @Test func aStaleErrorFromOneModeDoesNotFollowToTheOther() throws {
        let s = try make()
        s.store.lastError = "old problem"

        s.controller.switchTo(.mock)

        #expect(s.store.lastError == nil)
    }

    @Test func noRemindersAreScheduledForMockData() async throws {
        let s = try make()
        let scheduler = RecordingScheduler()
        let coordinator = NotificationCoordinator(
            store: s.store, scheduler: scheduler,
            settingsStore: NotificationSettingsStore(defaults: UserDefaults(suiteName: "renew-n-\(UUID().uuidString)")!),
            now: { day(2025, 5, 10) }, calendar: utc
        )
        s.store.add(Subscription(name: "Soon", price: 5, anchorDate: utc.date(byAdding: .day, value: 10, to: now)!))
        await coordinator.start()
        #expect(scheduler.lastPlan?.isEmpty == false)

        s.controller.switchTo(.mock)
        await coordinator.reschedule()
        #expect(scheduler.lastPlan == [])

        s.controller.switchTo(.real)
        await coordinator.reschedule()
        #expect(scheduler.lastPlan?.isEmpty == false)
    }

    @Test func screensFollowTheSwitch() throws {
        let s = try make()
        let vm = SubscriptionsViewModel(store: s.store, now: { day(2025, 5, 10) }, calendar: utc)
        #expect(vm.items.count == 1)

        s.controller.switchTo(.mock)
        #expect(vm.items.count == 15)

        s.controller.switchTo(.real)
        #expect(vm.items.count == 1)
    }

    @Test func aGroupFilterFromMockFallsBackWhenSwitchingBack() throws {
        let s = try make()
        let vm = SubscriptionsViewModel(store: s.store, now: { day(2025, 5, 10) }, calendar: utc)
        s.controller.switchTo(.mock)
        vm.scope = .group(MockData.family.id)

        s.controller.switchTo(.real)

        #expect(vm.isSelected(scope: .all))
        #expect(vm.items.count == 1)
    }

    @Test func theRealMockFactoryBuildsAWorkingSwiftDataStore() throws {
        let mock = try DataModeController.makeFilledMock()
        #expect(try mock.subscriptions().count == 18)
        #expect(try mock.groups().map(\.name) == ["Family", "Flat"])

        try mock.upsert(Subscription(name: "Written later", price: 1, anchorDate: day(2025, 5, 10)))
        #expect(try mock.subscriptions().count == 19)
    }
}
#endif
