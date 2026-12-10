import Foundation
import Testing
@testable import Renew

@Suite("Price input")
struct PriceInputTests {
    @Test(arguments: [
        ("9.99", "9.99"), ("9,99", "9.99"), ("12", "12"), (" 12 ", "12"),
        ("0.5", "0.5"), ("1200000", "1200000"),
    ])
    func acceptsPlainNumbers(text: String, expected: String) {
        #expect(PriceInput(text) == .valid(Decimal(string: expected, locale: Locale(identifier: "en_US_POSIX"))!))
    }

    @Test(arguments: ["abc", "12abc", "-5", "1,299.00", "1.2.3", "9.999", "9.", ".99", "٣", "1 2", "+5"])
    func rejectsAnythingElse(text: String) {
        #expect(PriceInput(text) == .invalid)
    }

    @Test func emptyAndZero() {
        #expect(PriceInput("") == .empty)
        #expect(PriceInput("   ") == .empty)
        #expect(PriceInput("0") == .notPositive)
        #expect(PriceInput("0.00") == .notPositive)
    }

    @Test func hugeNumbersAreRefused() {
        #expect(PriceInput("99999999") == .tooLarge)
    }

    @Test func priceIsExactDecimal() {
        // 17.99 typed as text must stay exactly 17.99, not a Double approximation.
        #expect(PriceInput("17.99") == .valid(Decimal(string: "17.99", locale: Locale(identifier: "en_US_POSIX"))!))
    }
}

@MainActor
@Suite("Manual add form")
struct ManualSubscriptionViewModelTests {
    private let now = day(2025, 5, 10)

    private func make(
        subscriptions: [Subscription] = [],
        members: [Member] = []
    ) -> (ManualSubscriptionViewModel, AppStore) {
        let store = AppStore(subscriptions: subscriptions, members: members)
        return (ManualSubscriptionViewModel(store: store, now: now, calendar: utc), store)
    }

    private func fill(_ vm: ManualSubscriptionViewModel, name: String = "Netflix", price: String = "15.49") {
        vm.name = name
        vm.priceText = price
    }

    @Test func startsEmptyAndInvalidWithoutShowingErrors() {
        let (vm, _) = make()
        #expect(!vm.isValid)
        #expect(vm.visibleNameError == nil)
        #expect(vm.visiblePriceError == nil)
    }

    @Test func errorsAppearAfterTheFirstSaveAttempt() {
        let (vm, store) = make()

        #expect(!vm.save())

        #expect(vm.visibleNameError == "Enter a name.")
        #expect(vm.visiblePriceError == "Enter a price.")
        #expect(store.subscriptions.isEmpty)
    }

    @Test func blankNameIsRejected() {
        let (vm, store) = make()
        fill(vm, name: "   ")
        #expect(!vm.save())
        #expect(store.subscriptions.isEmpty)
    }

    @Test func savesWithTrimmedTextAndExactPrice() throws {
        let (vm, store) = make()
        fill(vm, name: "  Netflix ", price: "15,49")
        vm.plan = " Premium "
        vm.category = .video

        #expect(vm.save())

        let saved = try #require(store.subscriptions.first)
        #expect(saved.name == "Netflix")
        #expect(saved.plan == "Premium")
        #expect(saved.price == Decimal(string: "15.49", locale: Locale(identifier: "en_US_POSIX")))
        #expect(saved.category == .video)
        #expect(saved.currency == store.currency)
        #expect(saved.status == .active)
        #expect(saved.period == .monthly)
    }

    @Test func chargeDateIsStoredAtNoon() throws {
        let (vm, store) = make()
        fill(vm)
        vm.chargeDate = utc.date(from: DateComponents(year: 2025, month: 6, day: 1, hour: 23, minute: 50))!

        vm.save()

        let saved = try #require(store.subscriptions.first)
        #expect(saved.anchorDate == utc.date(from: DateComponents(year: 2025, month: 6, day: 1, hour: 12)))
    }

    @Test func aPastChargeDateRollsForward() throws {
        let (vm, store) = make()
        fill(vm)
        vm.chargeDate = day(2025, 1, 5)

        vm.save()

        let saved = try #require(store.subscriptions.first)
        #expect(utc.startOfDay(for: saved.nextCharge(onOrAfter: now, calendar: utc)) == day(2025, 6, 5))
    }

    @Test(arguments: [
        (PeriodChoice.weekly, BillingPeriod.weekly), (.monthly, .monthly),
        (.quarterly, .quarterly), (.yearly, .yearly),
    ])
    func periodChoicesMapToBillingPeriods(choice: PeriodChoice, expected: BillingPeriod) {
        let (vm, _) = make()
        vm.periodChoice = choice
        #expect(vm.period == expected)
    }

    @Test func customDaysAreValidatedAndStored() throws {
        let (vm, store) = make()
        fill(vm)
        vm.periodChoice = .custom

        vm.customDaysText = "0"
        #expect(vm.period == nil)
        #expect(!vm.save())
        #expect(vm.visiblePeriodError != nil)

        vm.customDaysText = "366"
        #expect(vm.period == nil)

        vm.customDaysText = "abc"
        #expect(vm.period == nil)

        vm.customDaysText = " 45 "
        #expect(vm.period == .everyDays(45))
        #expect(vm.save())
        #expect(try #require(store.subscriptions.first).period == .everyDays(45))
    }

    @Test func customDaysAreIgnoredForOtherPeriods() {
        let (vm, _) = make()
        fill(vm)
        vm.customDaysText = "nonsense"
        vm.periodChoice = .yearly
        #expect(vm.isValid)
        #expect(vm.periodError == nil)
    }

    @Test func newSubscriptionsAreWithoutAGroupByDefault() throws {
        let (vm, store) = make()
        fill(vm)
        #expect(vm.groupID == nil)
        #expect(vm.members.isEmpty)

        vm.save()

        let saved = try #require(store.subscriptions.first)
        #expect(saved.groupID == nil)
        #expect(saved.memberID == nil)
    }

    @Test func choosingAGroupMakesTheOwnerThePayer() throws {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        let group = try #require(store.createGroup(named: "Family"))
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc)
        fill(vm)

        vm.selectGroup(group.id)

        #expect(vm.members.count == 1)
        #expect(vm.memberID == vm.members.first?.id)
        vm.save()
        let saved = try #require(store.subscriptions.first)
        #expect(saved.groupID == group.id)
        #expect(saved.memberID == vm.members.first?.id)
    }

    @Test func anotherMemberCanBeChosenAsThePayer() throws {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        let group = try #require(store.createGroup(named: "Family"))
        let anna = try #require(store.addMember(named: "Anna", isKid: false, to: group))
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc)
        fill(vm)
        vm.selectGroup(group.id)
        vm.memberID = anna.id

        vm.save()

        #expect(try #require(store.subscriptions.first).memberID == anna.id)
    }

    @Test func goingBackToPrivateForgetsThePayer() throws {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        let group = try #require(store.createGroup(named: "Family"))
        let vm = ManualSubscriptionViewModel(store: store, now: now, calendar: utc)
        fill(vm)
        vm.selectGroup(group.id)
        vm.selectGroup(nil)

        vm.save()

        let saved = try #require(store.subscriptions.first)
        #expect(saved.groupID == nil)
        #expect(saved.memberID == nil)
        #expect(vm.members.isEmpty)
    }

    @Test func warnsAboutADuplicateButDoesNotBlock() {
        let existing = makeSubscription("Netflix", in: 5, from: now)
        let (vm, store) = make(subscriptions: [existing])
        fill(vm, name: " netflix ")

        #expect(vm.duplicateNotice?.contains("already track") == true)
        #expect(vm.save())
        #expect(store.subscriptions.count == 2)
    }

    @Test func duplicateNoticeMentionsArchivedStatus() {
        let archived = makeSubscription("Hulu", in: 5, from: now, status: .cancelled)
        let (vm, _) = make(subscriptions: [archived])
        vm.name = "Hulu"
        #expect(vm.duplicateNotice?.contains("Cancelled") == true)
    }

    @Test func noDuplicateNoticeForANewName() {
        let (vm, _) = make(subscriptions: [makeSubscription("Netflix", in: 5, from: now)])
        vm.name = "Spotify"
        #expect(vm.duplicateNotice == nil)
    }

    @Test func showsTheMonthlyEquivalentForYearlyPrices() {
        let (vm, _) = make()
        vm.priceText = "120"
        vm.periodChoice = .yearly
        #expect(vm.monthlyEquivalent == "About \(Decimal(10).asCurrency("USD")) per month")

        vm.periodChoice = .monthly
        #expect(vm.monthlyEquivalent == nil)

        vm.periodChoice = .yearly
        vm.priceText = "oops"
        #expect(vm.monthlyEquivalent == nil)
    }

    @Test func savedSubscriptionAppearsInTheTotals() {
        let (vm, store) = make()
        fill(vm, price: "20")
        vm.save()
        #expect(store.monthlyTotal == 20)
    }
}
