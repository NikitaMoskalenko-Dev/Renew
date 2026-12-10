import Foundation
import Testing
@testable import Renew

@MainActor
@Suite("Subscriptions list view model")
struct SubscriptionsViewModelTests {
    private let now = day(2025, 5, 10)

    private func makeViewModel(_ subscriptions: [Subscription]) -> SubscriptionsViewModel {
        let store = AppStore(subscriptions: subscriptions, members: [])
        let now = self.now
        return SubscriptionsViewModel(store: store, now: { now }, calendar: utc)
    }

    @Test func sectionsSplitAtSevenDaysAndAreSorted() {
        let vm = makeViewModel([
            makeSubscription("E", in: 30, from: now),
            makeSubscription("A", in: 1, from: now),
            makeSubscription("D", in: 8, from: now),
            makeSubscription("C", in: 7, from: now),
            makeSubscription("B", in: 5, from: now),
        ])
        #expect(vm.sections.map(\.title) == ["This week", "Later"])
        #expect(vm.sections[0].items.map(\.subscription.name) == ["A", "B", "C"])
        #expect(vm.sections[1].items.map(\.subscription.name) == ["D", "E"])
    }

    @Test func emptySectionsAreOmitted() {
        let vm = makeViewModel([makeSubscription("Far", in: 20, from: now)])
        #expect(vm.sections.map(\.title) == ["Later"])
    }

    @Test func pausedAndCancelledAreNotListed() {
        let vm = makeViewModel([
            makeSubscription("Active", in: 2, from: now),
            makeSubscription("Paused", in: 3, from: now, status: .paused),
            makeSubscription("Cancelled", in: 4, from: now, status: .cancelled),
        ])
        #expect(vm.items.map(\.subscription.name) == ["Active"])
    }

    @Test func filterNarrowsAndTappingAgainClears() {
        let vm = makeViewModel([
            makeSubscription("Netflix", in: 1, from: now, category: .video),
            makeSubscription("Spotify", in: 2, from: now, category: .music),
        ])
        vm.select(.video)
        #expect(vm.items.map(\.subscription.name) == ["Netflix"])
        #expect(vm.isSelected(.video))

        vm.select(.video)
        #expect(vm.filter == nil)
        #expect(vm.items.count == 2)

        vm.select(.music)
        vm.select(nil)
        #expect(vm.items.count == 2)
        #expect(vm.isSelected(nil))
    }

    @Test func searchIsCaseInsensitive() {
        let vm = makeViewModel([
            makeSubscription("Netflix", in: 1, from: now),
            makeSubscription("Spotify", in: 2, from: now),
        ])
        vm.searchText = "NET"
        #expect(vm.items.map(\.subscription.name) == ["Netflix"])
        vm.searchText = "zzz"
        #expect(vm.isEmpty)
    }

    @Test func categoriesListOnlyPresentOnesInStableOrder() {
        let vm = makeViewModel([
            makeSubscription("A", in: 1, from: now, category: .music),
            makeSubscription("B", in: 2, from: now, category: .video),
            makeSubscription("C", in: 3, from: now, category: .cloud, status: .paused),
        ])
        #expect(vm.categories == [.video, .music])
    }

    @Test func summaryPluralizes() {
        #expect(makeViewModel([makeSubscription("A", in: 1, from: now)]).summary.hasSuffix("1 subscription"))
        let two = makeViewModel([makeSubscription("A", in: 1, from: now), makeSubscription("B", in: 2, from: now)])
        #expect(two.summary.hasSuffix("2 subscriptions"))
    }

    @Test func chargeDueTodayStaysInThisWeek() {
        let vm = makeViewModel([makeSubscription("Today", in: 0, from: now)])
        #expect(vm.sections.first?.title == "This week")
    }

    @Test func anEmptyStoreIsNotTheSameAsAnEmptySearch() {
        let empty = SubscriptionsViewModel(store: AppStore(subscriptions: [], members: []), now: { day(2025, 5, 10) }, calendar: utc)
        #expect(empty.hasNoSubscriptions)
        #expect(empty.isEmpty)
        #expect(empty.sections.isEmpty)

        let full = SubscriptionsViewModel(
            store: AppStore(subscriptions: [makeSubscription("Netflix", in: 3, from: day(2025, 5, 10))], members: []),
            now: { day(2025, 5, 10) }, calendar: utc
        )
        full.searchText = "zzz"
        #expect(!full.hasNoSubscriptions)
        #expect(full.isEmpty)
    }

    @Test func onlyArchivedSubscriptionsCountAsNothingTracked() {
        let archived = makeSubscription("Hulu", in: 3, from: day(2025, 5, 10), status: .cancelled)
        let vm = SubscriptionsViewModel(store: AppStore(subscriptions: [archived], members: []), now: { day(2025, 5, 10) }, calendar: utc)
        #expect(vm.hasNoSubscriptions)
    }
}
