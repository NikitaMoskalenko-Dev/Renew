import Foundation
import Testing
@testable import Renew

@MainActor
@Suite("Totals view model")
struct TotalsViewModelTests {
    private let now = day(2025, 5, 10)

    private func makeViewModel(_ subscriptions: [Subscription]) -> TotalsViewModel {
        let store = AppStore(subscriptions: subscriptions, members: [])
        let now = self.now
        return TotalsViewModel(store: store, now: { now }, calendar: utc)
    }

    @Test func categoryBarsAreSortedAndScaledToTheLargest() {
        let vm = makeViewModel([
            makeSubscription("A", in: 1, from: now, category: .music, price: 10),
            makeSubscription("B", in: 2, from: now, category: .video, price: 20),
        ])
        let bars = vm.categoryBars
        #expect(bars.map(\.category) == [.video, .music])
        #expect(bars[0].fraction == 1)
        #expect(bars[1].fraction == 0.5)
    }

    @Test func categoryBarsIgnoreArchivedSubscriptions() {
        let vm = makeViewModel([
            makeSubscription("A", in: 1, from: now, category: .music, price: 10),
            makeSubscription("B", in: 2, from: now, category: .video, price: 99, status: .paused),
        ])
        #expect(vm.categoryBars.map(\.category) == [.music])
    }

    @Test func noSubscriptionsGiveNoBars() {
        #expect(makeViewModel([]).categoryBars.isEmpty)
    }

    @Test func yearPeriodMultipliesAmounts() {
        let vm = makeViewModel([makeSubscription("A", in: 1, from: now, category: .video, price: 20)])
        let monthlyText = vm.categoryBars[0].amountText
        #expect(monthlyText == Decimal(20).asCurrency("USD"))
        #expect(vm.cardLabel == "Monthly spending")

        vm.period = .year
        #expect(vm.categoryBars[0].amountText == Decimal(240).asCurrency("USD"))
        #expect(vm.cardAmount == Decimal(240).asCurrency("USD"))
        #expect(vm.cardLabel == "Yearly spending")
    }

    @Test func yearlySubscriptionsAreNormalizedToMonthly() {
        let vm = makeViewModel([makeSubscription("Annual", in: 1, from: now, price: 120, period: .yearly)])
        #expect(vm.cardAmount == Decimal(10).asCurrency("USD"))
    }

    @Test func topItemsAreTheFiveMostExpensiveByMonthlyCost() {
        let vm = makeViewModel([
            makeSubscription("Five", in: 1, from: now, price: 5),
            makeSubscription("Thirty", in: 2, from: now, price: 30),
            makeSubscription("Ten", in: 3, from: now, price: 10),
            makeSubscription("Twenty", in: 4, from: now, price: 20),
            // 12 a year is 1 a month, so it must not outrank the others.
            makeSubscription("Annual", in: 5, from: now, price: 12, period: .yearly),
            makeSubscription("Two", in: 6, from: now, price: 2),
        ])
        #expect(vm.topItems.map(\.subscription.name) == ["Thirty", "Twenty", "Ten", "Five", "Two"])
    }

    @Test func subtitlePluralizes() {
        let one = makeViewModel([makeSubscription("A", in: 1, from: now)])
        #expect(one.cardSubtitle.hasPrefix("1 active subscription ·"))
        let two = makeViewModel([makeSubscription("A", in: 1, from: now), makeSubscription("B", in: 2, from: now)])
        #expect(two.cardSubtitle.hasPrefix("2 active subscriptions ·"))
    }

    @Test func anEmptyStoreGivesZeroesWithoutCrashing() {
        let vm = TotalsViewModel(store: AppStore(subscriptions: [], members: []), now: { day(2025, 5, 10) }, calendar: utc)
        #expect(vm.hasNoSubscriptions)
        #expect(vm.categoryBars.isEmpty)
        #expect(vm.topItems.isEmpty)
        #expect(vm.cardAmount == Decimal(0).asCurrency("USD"))
        #expect(vm.cardSubtitle.hasPrefix("0 active subscriptions"))
    }
}
