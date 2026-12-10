import Foundation
import Testing
@testable import Renew

@MainActor
@Suite("Import confirmation view model")
struct ImportConfirmationViewModelTests {
    private let group = SubscriptionGroup(name: "Family")
    private let me: Member
    private let anna: Member
    private let next = day(2025, 6, 1)

    init() {
        me = Member(name: "Me", groupID: group.id, role: .owner)
        anna = Member(name: "Anna", groupID: group.id)
    }

    private func candidate(_ name: String, price: Decimal? = 10, expired: Bool = false) -> ImportCandidate {
        ImportCandidate(name: name, plan: "", price: price, nextCharge: next, category: .video, isExpired: expired)
    }

    private func makeViewModel(_ candidates: [ImportCandidate], store: AppStore? = nil) -> (ImportConfirmationViewModel, AppStore) {
        let store = store ?? AppStore(subscriptions: [], members: [me, anna], groups: [group])
        return (ImportConfirmationViewModel(candidates: candidates, store: store), store)
    }

    @Test func confidentRowsStartSelectedExpiredAndUnreadableDoNot() {
        let good = candidate("Good")
        let expired = candidate("Expired", expired: true)
        let review = candidate("Review", price: nil)
        let (vm, _) = makeViewModel([good, expired, review])

        #expect(vm.isSelected(good))
        #expect(!vm.isSelected(expired))
        #expect(!vm.isSelected(review))
        #expect(vm.chosen.map(\.name) == ["Good"])
    }

    @Test func toggleSelectsAndDeselects() {
        let expired = candidate("Expired", expired: true)
        let (vm, _) = makeViewModel([expired])

        vm.toggle(expired)
        #expect(vm.isSelected(expired))
        vm.toggle(expired)
        #expect(!vm.isSelected(expired))
    }

    @Test func unreadablePriceCannotBeSelected() {
        let review = candidate("Review", price: nil)
        let (vm, _) = makeViewModel([review])

        vm.toggle(review)
        #expect(!vm.isSelected(review))
        #expect(!vm.canAdd)
    }

    @Test func buttonTitleFollowsSelection() {
        let a = candidate("A"), b = candidate("B"), c = candidate("C", expired: true)
        let (vm, _) = makeViewModel([a, b, c])
        #expect(vm.addButtonTitle == "Add 2 subscriptions")

        vm.toggle(b)
        #expect(vm.addButtonTitle == "Add 1 subscription")

        vm.toggle(a)
        #expect(vm.addButtonTitle == "Nothing selected")
        #expect(!vm.canAdd)
    }

    @Test func titleCountsAllCandidates() {
        let (vm, _) = makeViewModel([candidate("A"), candidate("B", expired: true), candidate("C", price: nil)])
        #expect(vm.title == "Found 3 subscriptions")
    }

    @Test func importedRowsStayPrivateUntilAGroupIsChosen() {
        let (vm, store) = makeViewModel([candidate("A")])
        #expect(vm.groupID == nil)
        #expect(vm.assignee == nil)
        #expect(vm.members.isEmpty)

        vm.confirm()

        #expect(store.subscriptions[0].groupID == nil)
        #expect(store.subscriptions[0].memberID == nil)
    }

    @Test func choosingAGroupMakesTheOwnerThePayer() {
        let (vm, _) = makeViewModel([candidate("A")])
        vm.selectGroup(group.id)
        #expect(vm.assignee == me.id)
        #expect(vm.members.map(\.id) == [me.id, anna.id])
    }

    @Test func confirmAddsOnlyChosenRowsToTheSelectedGroupAndMember() {
        let good = candidate("Good", price: 12.5)
        let expired = candidate("Expired", expired: true)
        let (vm, store) = makeViewModel([good, expired])
        vm.selectGroup(group.id)
        vm.assignee = anna.id

        vm.confirm()

        #expect(store.subscriptions.count == 1)
        #expect(store.subscriptions[0].name == "Good")
        #expect(store.subscriptions[0].price == 12.5)
        #expect(store.subscriptions[0].groupID == group.id)
        #expect(store.subscriptions[0].memberID == anna.id)
        #expect(store.subscriptions[0].anchorDate == next)
    }

    @Test func goingBackToPrivateForgetsThePayer() {
        let (vm, store) = makeViewModel([candidate("A")])
        vm.selectGroup(group.id)
        vm.selectGroup(nil)

        vm.confirm()

        #expect(store.subscriptions[0].groupID == nil)
        #expect(store.subscriptions[0].memberID == nil)
    }

    @Test func confirmDoesNothingWhenNothingIsSelected() {
        let expired = candidate("Expired", expired: true)
        let (vm, store) = makeViewModel([expired])

        vm.confirm()

        #expect(store.subscriptions.isEmpty)
    }

    @Test func rowsAlreadyInTheListAreNotSelectedAndCannotBe() {
        let existing = makeSubscription("Netflix", in: 5, from: next, price: 12)
        let store = AppStore(subscriptions: [existing], members: [me])
        let dup = candidate("Netflix", price: 12)
        let (vm, _) = makeViewModel([dup], store: store)

        #expect(vm.isAlreadyAdded(dup))
        #expect(!vm.isSelected(dup))
        vm.toggle(dup)
        #expect(!vm.isSelected(dup))
    }

    @Test func theSameNameAtAnotherPriceCanStillBeAdded() {
        let existing = makeSubscription("Netflix", in: 5, from: next, price: 12)
        let store = AppStore(subscriptions: [existing], members: [me])
        let other = candidate("Netflix", price: 22)
        let (vm, _) = makeViewModel([other], store: store)

        #expect(!vm.isAlreadyAdded(other))
        #expect(vm.isSelected(other))
    }

    @Test func enteringAMissingPriceSelectsTheRow() {
        let review = candidate("Review", price: nil)
        let (vm, _) = makeViewModel([review])

        let error = vm.setPrice("9,99", for: review)

        #expect(error == nil)
        #expect(vm.candidates[0].price == Decimal(string: "9.99", locale: Locale(identifier: "en_US_POSIX")))
        #expect(!vm.candidates[0].needsReview)
        #expect(vm.isSelected(vm.candidates[0]))
        #expect(vm.canAdd)
    }

    @Test func aBadPriceIsRefusedWithAMessage() {
        let review = candidate("Review", price: nil)
        let (vm, _) = makeViewModel([review])

        #expect(vm.setPrice("abc", for: review) != nil)
        #expect(vm.setPrice("", for: review) == "Enter a price.")
        #expect(vm.candidates[0].price == nil)
        #expect(!vm.canAdd)
    }

    @Test func aFixedPriceOnAnExpiredRowDoesNotSelectIt() {
        let expired = candidate("Old", price: nil, expired: true)
        let (vm, _) = makeViewModel([expired])

        vm.setPrice("5", for: expired)

        #expect(vm.candidates[0].price == 5)
        #expect(!vm.isSelected(vm.candidates[0]))
    }

    @Test func aFixedPriceIsWhatGetsAdded() {
        let review = candidate("Review", price: nil)
        let (vm, store) = makeViewModel([review])
        vm.setPrice("7.50", for: review)

        vm.confirm()

        #expect(store.subscriptions.map(\.price) == [Decimal(string: "7.5", locale: Locale(identifier: "en_US_POSIX"))!])
    }

    @Test func titleIsSingularForOneRow() {
        let (vm, _) = makeViewModel([candidate("A")])
        #expect(vm.title == "Found 1 subscription")
    }
}
