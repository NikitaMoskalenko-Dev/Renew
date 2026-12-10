import Foundation
import Testing
@testable import Renew

@Suite("Plan limits")
struct EntitlementsTests {
    @Test func theFreePlanHasOneGroupOfTwoPeople() {
        let free = Entitlements(isPro: false)
        #expect(free.maxGroups == 1)
        #expect(free.maxPeoplePerGroup == 2)
        #expect(free.canCreateGroup(existing: 0))
        #expect(!free.canCreateGroup(existing: 1))
        #expect(free.canAddPerson(currentCount: 1))
        #expect(!free.canAddPerson(currentCount: 2))
    }

    @Test func proHasNoLimits() {
        let pro = Entitlements(isPro: true)
        #expect(pro.maxGroups == nil)
        #expect(pro.maxPeoplePerGroup == nil)
        #expect(pro.canCreateGroup(existing: 50))
        #expect(pro.canAddPerson(currentCount: 500))
    }

    @Test func theFreePlanKeepsTheOldestGroups() {
        let groups = [SubscriptionGroup(name: "A"), SubscriptionGroup(name: "B"), SubscriptionGroup(name: "C")]
        #expect(Entitlements(isPro: false).usable(groups).map(\.name) == ["A"])
        #expect(Entitlements(isPro: true).usable(groups).count == 3)
    }
}

@MainActor
@Suite("Plan limits in the store")
struct StorePlanTests {
    private let now = day(2025, 5, 10)

    private func freeStore() -> AppStore {
        let store = AppStore(subscriptions: [], members: [], groups: [], isPro: false)
        store.rename(to: "Sam")
        return store
    }

    @Test func freeGetsOneGroupOfTwoPeople() throws {
        let store = freeStore()

        let group = try #require(store.createGroup(named: "Family"))
        #expect(store.createGroup(named: "Work") == nil)
        #expect(!store.canCreateGroup)
        #expect(store.groups == [group])

        #expect(store.canAddPerson(to: group))
        #expect(store.addMember(named: "Anna", isKid: false, to: group) != nil)
        #expect(!store.canAddPerson(to: group))
        #expect(store.addMember(named: "Mia", isKid: true, to: group) == nil)
        #expect(store.members(in: group).map(\.name) == ["Sam", "Anna"])
    }

    @Test func proHasNoLimits() throws {
        let store = AppStore(subscriptions: [], members: [], groups: [], isPro: true)
        let group = try #require(store.createGroup(named: "One"))
        #expect(store.createGroup(named: "Two") != nil)
        for name in ["A", "B", "C", "D"] { #expect(store.addMember(named: name, isKid: false, to: group) != nil) }
        #expect(store.groups.count == 2)
        #expect(store.members(in: group).count == 5)
    }

    @Test func droppingToFreeHidesTheExtraGroupsAndProBringsThemBack() throws {
        let store = AppStore(subscriptions: [], members: [], groups: [], isPro: true)
        store.rename(to: "Sam")
        let first = try #require(store.createGroup(named: "Family"))
        let second = try #require(store.createGroup(named: "Work"))
        let sub = Subscription(name: "Slack", price: 10, anchorDate: now, groupID: second.id)
        store.add(sub)
        store.assign(sub, to: second)

        store.setPro(false)

        #expect(store.groups == [first])
        #expect(store.lockedGroupCount == 1)
        #expect(store.members.allSatisfy { $0.groupID == first.id })
        // What was shared with the hidden group is still there, as one of the user's own.
        let hidden = try #require(store.subscription(id: sub.id))
        #expect(store.group(for: hidden) == nil)
        #expect(store.isMine(hidden))

        store.setPro(true)

        #expect(store.groups == [first, second])
        #expect(store.lockedGroupCount == 0)
        #expect(store.group(for: hidden) == second)
    }

    @Test func nothingIsDeletedWhenThePlanDrops() throws {
        let repository = InMemoryRenewRepository()
        let store = AppStore(repository: repository, isPro: true)
        store.createGroup(named: "A")
        store.createGroup(named: "B")

        store.setPro(false)

        #expect(try repository.groups().count == 2)
        #expect(try repository.members().count == 2)
    }

    @Test func theStoreReportsChangesOfThePlanOnce() {
        let store = freeStore()
        var seen: [Bool] = []
        store.onProChange = { seen.append($0) }

        store.setPro(true)
        store.setPro(true)
        store.setPro(false)

        #expect(seen == [true, false])
        #expect(!store.isPro)
    }
}

@MainActor
@Suite("Mine and all together")
struct MineScopeTests {
    private let now = day(2025, 5, 10)

    private func make() throws -> (AppStore, SubscriptionGroup, Member, Member) {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        store.rename(to: "Sam")
        let group = try #require(store.createGroup(named: "Family"))
        let me = try #require(store.owner(of: group))
        let anna = try #require(store.addMember(named: "Anna", isKid: false, to: group))
        return (store, group, me, anna)
    }

    @Test func mineMeansPrivateOrSharedButPaidByMe() throws {
        let (store, group, me, anna) = try make()
        let privateOne = Subscription(name: "Private", price: 1, anchorDate: now)
        let paidByMe = Subscription(name: "Paid by me", price: 2, anchorDate: now, memberID: me.id, groupID: group.id)
        let paidByAnna = Subscription(name: "Paid by Anna", price: 3, anchorDate: now, memberID: anna.id, groupID: group.id)
        let nobody = Subscription(name: "Nobody", price: 4, anchorDate: now, groupID: group.id)

        #expect(store.isMine(privateOne))
        #expect(store.isMine(paidByMe))
        #expect(!store.isMine(paidByAnna))
        #expect(!store.isMine(nobody))
    }

    @Test func theMainListStartsAllTogetherAndNamesTheGroups() throws {
        let (store, group, me, anna) = try make()
        store.add(Subscription(name: "Private", price: 1, anchorDate: utc.date(byAdding: .day, value: 1, to: now)!))
        store.add(Subscription(name: "Mine shared", price: 2, anchorDate: utc.date(byAdding: .day, value: 2, to: now)!, memberID: me.id, groupID: group.id))
        store.add(Subscription(name: "Annas", price: 3, anchorDate: utc.date(byAdding: .day, value: 3, to: now)!, memberID: anna.id, groupID: group.id))
        let vm = SubscriptionsViewModel(store: store, now: { day(2025, 5, 10) }, calendar: utc)

        #expect(vm.isSelected(scope: .all))
        #expect(vm.items.map(\.subscription.name) == ["Private", "Mine shared", "Annas"])
        #expect(vm.items.map(\.groupName) == [nil, "Family", "Family"])
    }

    @Test func mineLeavesOutWhatOthersPay() throws {
        let (store, group, me, anna) = try make()
        store.add(Subscription(name: "Private", price: 10, anchorDate: utc.date(byAdding: .day, value: 1, to: now)!))
        store.add(Subscription(name: "Mine shared", price: 20, anchorDate: utc.date(byAdding: .day, value: 2, to: now)!, memberID: me.id, groupID: group.id))
        store.add(Subscription(name: "Annas", price: 40, anchorDate: utc.date(byAdding: .day, value: 3, to: now)!, memberID: anna.id, groupID: group.id))
        let vm = SubscriptionsViewModel(store: store, now: { day(2025, 5, 10) }, calendar: utc)

        vm.scope = .mine

        #expect(vm.items.map(\.subscription.name) == ["Private", "Mine shared"])
        #expect(vm.summary == "\(Decimal(30).asCurrency("USD")) per month · 2 subscriptions")
    }

    @Test func aGroupsOwnListDoesNotRepeatItsName() throws {
        let (store, group, me, _) = try make()
        store.add(Subscription(name: "Shared", price: 2, anchorDate: utc.date(byAdding: .day, value: 2, to: now)!, memberID: me.id, groupID: group.id))
        let vm = SubscriptionsViewModel(store: store, now: { day(2025, 5, 10) }, calendar: utc)

        vm.scope = .group(group.id)

        #expect(vm.items.map(\.groupName) == [nil])
    }

    @Test func theGroupsScreensKnowAboutTheFreePlan() throws {
        let store = AppStore(subscriptions: [], members: [], groups: [], isPro: false)
        let vm = GroupsViewModel(store: store)
        #expect(vm.showsFreePlanNote)
        #expect(vm.canCreateGroup)

        let group = try #require(vm.createGroup(named: "Family"))
        #expect(!vm.canCreateGroup)

        let detail = GroupDetailViewModel(groupID: group.id, store: store)
        #expect(detail.canAddPerson)
        detail.addMember(named: "Anna", isKid: false)
        #expect(!detail.canAddPerson)

        store.setPro(true)
        #expect(!vm.showsFreePlanNote)
        #expect(vm.canCreateGroup)
        #expect(detail.canAddPerson)
    }

    @Test func lockedGroupsAreCountedForTheNote() throws {
        let store = AppStore(subscriptions: [], members: [], groups: [], isPro: true)
        store.createGroup(named: "A")
        store.createGroup(named: "B")
        let vm = GroupsViewModel(store: store)

        store.setPro(false)

        #expect(vm.lockedGroupCount == 1)
        #expect(vm.rows.count == 1)
    }
}
