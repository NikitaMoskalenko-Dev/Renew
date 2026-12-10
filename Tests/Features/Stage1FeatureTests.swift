import Foundation
import Testing
@testable import Renew

private let posix = Locale(identifier: "en_US_POSIX")

@MainActor
@Suite("Editing a subscription")
struct EditSubscriptionTests {
    private let now = day(2025, 5, 10)

    @Test func theFormStartsFilledInAndSavesOverTheSameSubscription() throws {
        var original = makeSubscription("Netflix", in: 5, from: now, category: .video, price: 15.49)
        original.plan = "Premium"
        original.currency = "EUR"
        original.note = "Old note"
        let store = AppStore(subscriptions: [original])
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc, editing: original)

        #expect(vm.isEditing)
        #expect(vm.name == "Netflix")
        #expect(vm.plan == "Premium")
        #expect(vm.priceText == "15.49")
        #expect(vm.currency == "EUR")
        #expect(vm.category == .video)
        #expect(vm.note == "Old note")
        #expect(utc.isDate(vm.chargeDate, inSameDayAs: day(2025, 5, 15)))

        vm.priceText = "17.99"
        vm.note = " New note "
        #expect(vm.save())

        #expect(store.subscriptions.count == 1)
        let saved = try #require(store.subscription(id: original.id))
        #expect(saved.price == Decimal(string: "17.99", locale: posix))
        #expect(saved.note == "New note")
        #expect(saved.currency == "EUR")
        // The date was not touched, so the original anchor stays.
        #expect(saved.anchorDate == original.anchorDate)
    }

    @Test func aMonthEndAnchorSurvivesAnEditThatKeepsTheDate() throws {
        let original = Subscription(name: "Gym", price: 30, anchorDate: day(2025, 1, 31))
        let store = AppStore(subscriptions: [original])
        let vm = ManualSubscriptionViewModel(store: store, now: day(2025, 2, 10), calendar: utc, editing: original)
        vm.name = "Gym+"
        #expect(vm.save())
        #expect(store.subscription(id: original.id)?.anchorDate == day(2025, 1, 31))
    }

    @Test func editingKeepsStatusAndIgnoresTheFreeLimit() throws {
        let five = (1...5).map { makeSubscription("S\($0)", in: $0, from: now) }
        var paused = five[0]
        paused.status = .paused
        let store = AppStore(subscriptions: [paused] + five.dropFirst(), isPro: false)
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc, editing: paused)
        vm.name = "Renamed"
        #expect(vm.save())
        #expect(store.subscription(id: paused.id)?.status == .paused)
        #expect(store.subscription(id: paused.id)?.name == "Renamed")
    }

    @Test func aDuplicateNoticeDoesNotPointAtItself() {
        let original = makeSubscription("Netflix", in: 5, from: now)
        let vm = ManualSubscriptionViewModel(store: AppStore(subscriptions: [original]), now: now, calendar: utc, editing: original)
        #expect(vm.duplicateNotice == nil)
    }

    @Test func addingASixthOnTheFreePlanShowsTheLimit() {
        let store = AppStore(subscriptions: (1...5).map { makeSubscription("S\($0)", in: $0, from: now) }, isPro: false)
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc)
        vm.name = "Sixth"
        vm.priceText = "5"
        #expect(!vm.save())
        #expect(vm.isShowingLimit)
        #expect(store.subscriptions.count == 5)
    }

    @Test func aTrialMakesItsEndTheFirstCharge() throws {
        let store = AppStore()
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc)
        vm.name = "Calm"
        vm.priceText = "69.99"
        vm.periodChoice = .yearly
        vm.hasTrial = true
        vm.trialEndDate = day(2025, 5, 17)
        #expect(vm.save())
        let saved = try #require(store.subscriptions.first)
        #expect(saved.trialEndDate == utc.date(from: DateComponents(year: 2025, month: 5, day: 17, hour: 12)))
        #expect(utc.startOfDay(for: saved.nextCharge(onOrAfter: now, calendar: utc)) == day(2025, 5, 17))
    }

    @Test func theCurrencyCanBeChosenPerSubscription() throws {
        let store = AppStore()
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc)
        vm.name = "Deezer"
        vm.priceText = "11.99"
        vm.currency = "PLN"
        #expect(vm.save())
        #expect(store.subscriptions.first?.currency == "PLN")
    }
}

@MainActor
@Suite("Adding from the catalog")
struct CatalogFormTests {
    private let service = CatalogService(
        id: "spotify", name: "Spotify", category: .music, aliases: ["spotify"],
        plans: [
            .init(name: "Family", period: "monthly", prices: ["USD": "19.99", "EUR": "17.99"]),
            .init(name: "Yearly", period: "yearly", prices: ["GBP": "99"]),
        ]
    )

    @Test func aPlanFillsNamePriceAndPeriodInTheMainCurrency() {
        let store = AppStore()
        store.setCurrency("EUR")
        let vm = ManualSubscriptionViewModel(store: store, service: service, plan: service.plans[0], now: day(2025, 5, 10), calendar: utc)
        #expect(vm.name == "Spotify")
        #expect(vm.plan == "Family")
        #expect(vm.category == .music)
        #expect(vm.currency == "EUR")
        #expect(vm.priceText == "17.99")
        #expect(vm.periodChoice == .monthly)
    }

    @Test func withoutThatCurrencyItUsesOneTheCatalogKnows() {
        let vm = ManualSubscriptionViewModel(store: AppStore(), service: service, plan: service.plans[1], now: day(2025, 5, 10), calendar: utc)
        #expect(vm.currency == "GBP")
        #expect(vm.priceText == "99")
        #expect(vm.periodChoice == .yearly)
    }

    @Test func theSavedSubscriptionRemembersItsService() throws {
        let store = AppStore()
        let vm = ManualSubscriptionViewModel(store: store, service: service, plan: service.plans[0], now: day(2025, 5, 10), calendar: utc)
        #expect(vm.save())
        #expect(store.subscriptions.first?.catalogID == "spotify")
    }
}

@MainActor
@Suite("Calendar")
struct CalendarViewModelTests {
    private let now = day(2025, 5, 10)

    private func make(_ subscriptions: [Subscription]) -> CalendarViewModel {
        CalendarViewModel(store: AppStore(subscriptions: subscriptions), now: { day(2025, 5, 10) }, calendar: utc)
    }

    @Test func chargesOfTheNext30DaysAreGroupedByDay() {
        let vm = make([
            makeSubscription("Monthly", in: 2, from: now),
            makeSubscription("Weekly", in: 0, from: now, period: .weekly),
            makeSubscription("Later", in: 40, from: now),
            makeSubscription("Paused", in: 3, from: now, status: .paused),
        ])
        let days = vm.sections.map(\.date)
        #expect(days == [day(2025, 5, 10), day(2025, 5, 12), day(2025, 5, 17), day(2025, 5, 24), day(2025, 5, 31), day(2025, 6, 7)])
        #expect(vm.sections[1].charges.map(\.item.subscription.name) == ["Monthly"])
        #expect(vm.sections.flatMap(\.charges).allSatisfy { $0.item.subscription.name != "Paused" })
        #expect(vm.sections.first?.title.hasPrefix("Today") == true)
    }

    @Test func theSummaryAddsEveryChargeOfTheWindow() {
        let vm = make([makeSubscription("Weekly", in: 0, from: now, price: 5, period: .weekly)])
        // Five weekly charges fall inside 30 days.
        #expect(vm.summary == "Next 30 days: \(Decimal(25).asCurrency("USD"))")
    }

    @Test func aTrialEndingChargeIsMarked() {
        let trial = Subscription(name: "Trial", price: 9, anchorDate: day(2025, 5, 15), trialEndDate: day(2025, 5, 15))
        let vm = make([trial])
        #expect(vm.sections.first?.charges.first?.endsTrial == true)
    }

    @Test func nothingDueGivesAnEmptyCalendar() {
        #expect(make([makeSubscription("Later", in: 45, from: now)]).isEmpty)
    }
}
