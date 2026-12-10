import Foundation
import Testing
@testable import Renew

@MainActor
@Suite("Subscription detail: pause, cancel, delete")
struct SubscriptionDetailViewModelTests {
    private let now = day(2025, 5, 10)
    private let group = SubscriptionGroup(name: "Family")
    private let anna: Member

    init() {
        anna = Member(name: "Anna", groupID: group.id)
    }

    private func make(status: SubscriptionStatus = .active) -> (SubscriptionDetailViewModel, AppStore, Subscription) {
        let subscription = makeSubscription("Netflix", in: 3, from: now, category: .video, price: 20, status: status, member: anna)
        let store = AppStore(subscriptions: [subscription], members: [anna], groups: [group])
        let now = self.now
        let viewModel = SubscriptionDetailViewModel(subscriptionID: subscription.id, store: store, now: { now }, calendar: utc)
        return (viewModel, store, subscription)
    }

    // MARK: Pause

    @Test func pauseMovesAnActiveSubscriptionToTheArchive() {
        let (vm, store, _) = make()

        vm.pause()

        #expect(vm.subscription?.status == .paused)
        #expect(store.activeSubscriptions.isEmpty)
        #expect(store.archivedSubscriptions.map(\.name) == ["Netflix"])
        #expect(vm.statusText == "Paused")
    }

    @Test func pauseDoesNotAskForConfirmation() {
        let (vm, _, _) = make()
        vm.pause()
        #expect(vm.confirmation == nil)
    }

    @Test func pauseIsIgnoredWhenNotActive() {
        let (vm, _, _) = make(status: .cancelled)
        #expect(!vm.canPause)

        vm.pause()

        #expect(vm.subscription?.status == .cancelled)
    }

    // MARK: Resume

    @Test func resumeBringsAPausedSubscriptionBack() {
        let (vm, store, _) = make(status: .paused)
        #expect(vm.canResume)
        #expect(vm.resumeTitle == "Resume tracking")

        vm.resume()

        #expect(vm.subscription?.status == .active)
        #expect(store.archivedSubscriptions.isEmpty)
    }

    @Test func aCancelledSubscriptionCanBeReactivated() {
        let (vm, _, _) = make(status: .cancelled)
        #expect(vm.resumeTitle == "Reactivate")

        vm.resume()

        #expect(vm.subscription?.status == .active)
    }

    @Test func resumeIsIgnoredWhenAlreadyActive() {
        let (vm, _, _) = make()
        #expect(!vm.canResume)
        vm.resume()
        #expect(vm.subscription?.status == .active)
    }

    // MARK: Cancel

    @Test func cancelNeedsConfirmation() {
        let (vm, _, _) = make()

        vm.request(.cancel)

        // Nothing has happened yet, only the confirmation is up.
        #expect(vm.confirmation == .cancel)
        #expect(vm.subscription?.status == .active)
        #expect(vm.confirmationTitle == "Mark Netflix as cancelled?")
        #expect(vm.confirmButtonTitle == "Mark as cancelled")
        #expect(vm.confirmationMessage.contains("provider"))
    }

    @Test func confirmingCancelMarksItCancelledAndClearsTheConfirmation() {
        let (vm, store, _) = make()
        vm.request(.cancel)

        vm.confirm()

        #expect(vm.subscription?.status == .cancelled)
        #expect(vm.confirmation == nil)
        #expect(store.activeSubscriptions.isEmpty)
        #expect(vm.statusText == "Cancelled")
    }

    @Test func dismissingTheConfirmationChangesNothing() {
        let (vm, _, _) = make()
        vm.request(.cancel)

        vm.confirmation = nil
        vm.confirm()

        #expect(vm.subscription?.status == .active)
    }

    @Test func aPausedSubscriptionCanBeCancelled() {
        let (vm, _, _) = make(status: .paused)
        #expect(vm.canCancel)

        vm.request(.cancel)
        vm.confirm()

        #expect(vm.subscription?.status == .cancelled)
    }

    @Test func cancellingAnAlreadyCancelledSubscriptionIsNotOffered() {
        let (vm, _, _) = make(status: .cancelled)
        #expect(!vm.canCancel)

        vm.request(.cancel)

        #expect(vm.confirmation == nil)
    }

    // MARK: Delete

    @Test func deleteNeedsConfirmation() {
        let (vm, store, _) = make()

        vm.request(.delete)

        #expect(vm.confirmation == .delete)
        #expect(vm.confirmationTitle == "Delete Netflix?")
        #expect(vm.confirmButtonTitle == "Delete")
        #expect(store.subscriptions.count == 1)
    }

    @Test func confirmingDeleteRemovesItAndMarksTheScreenAsGone() {
        let (vm, store, _) = make()
        #expect(!vm.isGone)
        vm.request(.delete)

        vm.confirm()

        #expect(store.subscriptions.isEmpty)
        #expect(vm.isGone)
        #expect(vm.subscription == nil)
    }

    @Test func anArchivedSubscriptionCanBeDeleted() {
        let (vm, store, _) = make(status: .cancelled)

        vm.request(.delete)
        vm.confirm()

        #expect(store.subscriptions.isEmpty)
    }

    @Test func deleteOnlyRemovesTheOpenedSubscription() {
        let keep = makeSubscription("Keep", in: 5, from: now)
        let remove = makeSubscription("Remove", in: 6, from: now)
        let store = AppStore(subscriptions: [keep, remove], members: [])
        let now = self.now
        let vm = SubscriptionDetailViewModel(subscriptionID: remove.id, store: store, now: { now }, calendar: utc)

        vm.request(.delete)
        vm.confirm()

        #expect(store.subscriptions.map(\.name) == ["Keep"])
    }

    // MARK: Display

    @Test func nextChargeIsShownOnlyForActiveSubscriptions() {
        let (active, _, _) = make()
        #expect(active.nextChargeText?.hasPrefix("in 3 days") == true)

        let (paused, _, _) = make(status: .paused)
        #expect(paused.nextChargeText == nil)
    }

    @Test func showsMemberAndPrice() {
        let (vm, _, _) = make()
        #expect(vm.memberName == "Anna")
        #expect(vm.priceText.hasSuffix("per month"))
    }

    @Test func statusChangesAreVisibleThroughTheSameViewModel() {
        let (vm, store, subscription) = make()

        store.setStatus(.paused, for: subscription)

        #expect(vm.statusText == "Paused")
        #expect(vm.canResume)
    }
}

@MainActor
@Suite("Opening details from the list")
struct OpeningDetailsTests {
    @Test func openSelectsTheRowAndBuildsAViewModelForIt() {
        let now = day(2025, 5, 10)
        let netflix = makeSubscription("Netflix", in: 1, from: now)
        let store = AppStore(subscriptions: [netflix], members: [])
        let list = SubscriptionsViewModel(store: store, now: { now }, calendar: utc)
        let item = list.items[0]

        list.open(item)
        let detail = list.makeDetailViewModel(for: item)

        #expect(list.selected == item)
        #expect(detail.subscriptionID == netflix.id)
    }

    @Test func aPausedSubscriptionDisappearsFromTheListButStaysInTheArchive() {
        let now = day(2025, 5, 10)
        let netflix = makeSubscription("Netflix", in: 1, from: now)
        let store = AppStore(subscriptions: [netflix], members: [])
        let list = SubscriptionsViewModel(store: store, now: { now }, calendar: utc)
        let detail = list.makeDetailViewModel(for: list.items[0])

        detail.pause()

        #expect(list.items.isEmpty)
        #expect(store.archivedSubscriptions.map(\.name) == ["Netflix"])
    }
}
