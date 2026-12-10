import Foundation
import Testing
@testable import Renew

@MainActor
@Suite("Group roles")
struct GroupRoleTests {
    @Test func rolesGrantTheRightPowers() {
        #expect(GroupRole.owner.canEditSubscriptions)
        #expect(GroupRole.owner.canManageGroup)
        #expect(GroupRole.editor.canEditSubscriptions)
        #expect(!GroupRole.editor.canManageGroup)
        #expect(!GroupRole.viewer.canEditSubscriptions)
        #expect(!GroupRole.viewer.canManageGroup)
    }

    @Test func anUnknownRoleBecomesEditor() {
        #expect(GroupRole(storage: "superuser") == .editor)
        #expect(GroupRole(storage: "owner") == .owner)
    }
}

@MainActor
@Suite("Groups in the app store")
struct AppStoreGroupTests {
    private let now = day(2025, 5, 10)

    private func makeStore(profile: String = "Sam") -> AppStore {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        store.rename(to: profile)
        return store
    }

    @Test func creatingAGroupAlsoCreatesItsOwner() throws {
        let store = makeStore()

        let group = try #require(store.createGroup(named: "  Family "))

        #expect(store.groups == [group])
        #expect(group.name == "Family")
        let owner = try #require(store.owner(of: group))
        #expect(owner.name == "Sam")
        #expect(owner.role == .owner)
        #expect(owner.groupID == group.id)
    }

    @Test func aBlankNameCreatesNothing() {
        let store = makeStore()
        #expect(store.createGroup(named: "   ") == nil)
        #expect(store.groups.isEmpty)
        #expect(store.members.isEmpty)
    }

    @Test func renamingKeepsTheGroupAndIgnoresBlankNames() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))

        store.renameGroup(group, to: "Home")
        store.renameGroup(group, to: "  ")

        #expect(store.groups.map(\.name) == ["Home"])
    }

    @Test func membersJoinAGroupAsEditors() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))

        let kid = try #require(store.addMember(named: " Mia ", isKid: true, to: group))

        #expect(kid.name == "Mia")
        #expect(kid.isKid)
        #expect(kid.role == .editor)
        #expect(store.members(in: group).map(\.name) == ["Sam", "Mia"])
        #expect(store.addMember(named: "", isKid: false, to: group) == nil)
    }

    @Test func peopleOfOneGroupAreNotInAnother() throws {
        let store = makeStore()
        let family = try #require(store.createGroup(named: "Family"))
        let work = try #require(store.createGroup(named: "Work"))
        store.addMember(named: "Anna", isKid: false, to: family)

        #expect(store.members(in: family).map(\.name) == ["Sam", "Anna"])
        #expect(store.members(in: work).map(\.name) == ["Sam"])
    }

    @Test func deletingAGroupKeepsItsSubscriptionsAsPrivateOnes() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))
        let anna = try #require(store.addMember(named: "Anna", isKid: false, to: group))
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: now, memberID: anna.id, groupID: group.id)
        store.add(sub)

        store.deleteGroup(group)

        #expect(store.groups.isEmpty)
        #expect(store.members.isEmpty)
        let kept = try #require(store.subscription(id: sub.id))
        #expect(kept.groupID == nil)
        #expect(kept.memberID == nil)
        #expect(store.privateSubscriptions.map(\.name) == ["Netflix"])
    }

    @Test func theOwnerCannotBeRemovedButOthersCan() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))
        let owner = try #require(store.owner(of: group))
        let anna = try #require(store.addMember(named: "Anna", isKid: false, to: group))
        let sub = Subscription(name: "Spotify", price: 10, anchorDate: now, memberID: anna.id, groupID: group.id)
        store.add(sub)

        store.removeMember(owner)
        #expect(store.members(in: group).count == 2)

        store.removeMember(anna)
        #expect(store.members(in: group).map(\.name) == ["Sam"])
        let kept = try #require(store.subscription(id: sub.id))
        #expect(kept.groupID == group.id)
        #expect(kept.memberID == nil)
    }

    @Test func sharingASubscriptionMakesTheOwnerThePayerByDefault() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))
        let owner = try #require(store.owner(of: group))
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: now)
        store.add(sub)

        store.assign(sub, to: group)

        let shared = try #require(store.subscription(id: sub.id))
        #expect(shared.groupID == group.id)
        #expect(shared.memberID == owner.id)
        #expect(store.group(for: shared) == group)
    }

    @Test func aPayerFromAnotherGroupIsNotAccepted() throws {
        let store = makeStore()
        let family = try #require(store.createGroup(named: "Family"))
        let work = try #require(store.createGroup(named: "Work"))
        let colleague = try #require(store.addMember(named: "Kim", isKid: false, to: work))
        let sub = Subscription(name: "Slack", price: 10, anchorDate: now)
        store.add(sub)

        store.assign(sub, to: family, payer: colleague)

        let shared = try #require(store.subscription(id: sub.id))
        #expect(shared.memberID == store.owner(of: family)?.id)
    }

    @Test func makingASubscriptionPrivateForgetsGroupAndPayer() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: now)
        store.add(sub)
        store.assign(sub, to: group)

        store.assign(try #require(store.subscription(id: sub.id)), to: nil)

        let result = try #require(store.subscription(id: sub.id))
        #expect(result.groupID == nil)
        #expect(result.memberID == nil)
    }

    @Test func setPayerWorksOnlyInsideTheSubscriptionsGroup() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))
        let anna = try #require(store.addMember(named: "Anna", isKid: false, to: group))
        let sub = Subscription(name: "Netflix", price: 10, anchorDate: now)
        store.add(sub)
        store.assign(sub, to: group)

        store.setPayer(anna, for: try #require(store.subscription(id: sub.id)))
        #expect(store.subscription(id: sub.id)?.memberID == anna.id)

        store.setPayer(nil, for: try #require(store.subscription(id: sub.id)))
        #expect(store.subscription(id: sub.id)?.memberID == nil)
    }

    @Test func aSubscriptionOfAMissingGroupCountsAsPrivate() {
        let sub = Subscription(name: "Orphan", price: 5, anchorDate: now, groupID: UUID())
        let store = AppStore(subscriptions: [sub], members: [], groups: [])
        #expect(store.group(for: sub) == nil)
        #expect(store.privateSubscriptions.map(\.name) == ["Orphan"])
    }

    @Test func membersFromBeforeGroupsAreNotShown() {
        let old = Member(name: "Old mock member")
        let store = AppStore(subscriptions: [], members: [old], groups: [])
        #expect(store.members.isEmpty)
    }

    @Test func importedRowsGoToTheChosenGroupOrStayPrivate() throws {
        let store = makeStore()
        let group = try #require(store.createGroup(named: "Family"))
        let owner = try #require(store.owner(of: group))
        let row = ImportCandidate(name: "Netflix", plan: "", price: 10, nextCharge: now, category: .video)

        store.add([row], group: group, member: owner)
        store.add([row], group: nil, member: owner)

        #expect(store.subscriptions[0].groupID == group.id)
        #expect(store.subscriptions[0].memberID == owner.id)
        #expect(store.subscriptions[1].groupID == nil)
        #expect(store.subscriptions[1].memberID == nil)
    }
}

@MainActor
@Suite("Groups screens")
struct GroupsViewModelTests {
    private let now = day(2025, 5, 10)

    private func makeStore() -> AppStore {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        store.rename(to: "Sam")
        return store
    }

    @Test func theTabStartsWithoutGroups() {
        let vm = GroupsViewModel(store: makeStore())
        #expect(!vm.hasGroups)
        #expect(vm.rows.isEmpty)
    }

    @Test func rowsSummariseEachGroup() throws {
        let store = makeStore()
        let family = try #require(store.createGroup(named: "Family"))
        store.addMember(named: "Anna", isKid: false, to: family)
        store.add(Subscription(name: "Netflix", price: 20, anchorDate: now, groupID: family.id))
        store.add(Subscription(name: "Old", price: 5, anchorDate: now, groupID: family.id, status: .cancelled))
        let vm = GroupsViewModel(store: store)

        let row = try #require(vm.rows.first)

        #expect(row.group == family)
        #expect(row.memberCount == 2)
        #expect(row.activeCount == 1)
        #expect(row.monthlyTotal == Decimal(20).asCurrency("USD"))
    }

    @Test func privateSubscriptionsAreSummarisedSeparately() throws {
        let store = makeStore()
        let family = try #require(store.createGroup(named: "Family"))
        store.add(Subscription(name: "Mine", price: 10, anchorDate: now))
        store.add(Subscription(name: "Shared", price: 99, anchorDate: now, groupID: family.id))
        let vm = GroupsViewModel(store: store)

        #expect(vm.privateSummary == "1 subscription · \(Decimal(10).asCurrency("USD"))")
    }

    @Test func creatingAGroupThroughTheViewModel() {
        let vm = GroupsViewModel(store: makeStore())
        #expect(vm.createGroup(named: "Flat") != nil)
        #expect(vm.hasGroups)
        #expect(vm.createGroup(named: "") == nil)
    }
}

@MainActor
@Suite("Group screen")
struct GroupDetailViewModelTests {
    private let now = day(2025, 5, 10)

    private func make() throws -> (GroupDetailViewModel, AppStore, SubscriptionGroup) {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        store.rename(to: "Sam")
        let group = try #require(store.createGroup(named: "Family"))
        let vm = GroupDetailViewModel(groupID: group.id, store: store, now: { day(2025, 5, 10) }, calendar: utc)
        return (vm, store, group)
    }

    @Test func showsMembersWithWhatTheyPay() throws {
        let (vm, store, group) = try make()
        let anna = try #require(store.addMember(named: "Anna", isKid: false, to: group))
        store.add(Subscription(name: "Netflix", price: 20, anchorDate: now, memberID: anna.id, groupID: group.id))
        store.add(Subscription(name: "Spotify", price: 10, anchorDate: now, memberID: anna.id, groupID: group.id))

        let rows = vm.memberRows

        #expect(rows.map(\.member.name) == ["Sam", "Anna"])
        #expect(rows[0].activeCount == 0)
        #expect(rows[1].activeCount == 2)
        #expect(rows[1].monthlyTotal == Decimal(30).asCurrency("USD"))
        #expect(vm.summary == "\(Decimal(30).asCurrency("USD")) per month · 2 subscriptions")
    }

    @Test func listsActiveSharedSubscriptionsSoonestFirst() throws {
        let (vm, store, group) = try make()
        store.add(makeSubscription("Later", in: 20, from: now))
        store.add(Subscription(name: "Soon", price: 5, anchorDate: utc.date(byAdding: .day, value: 3, to: now)!, groupID: group.id))
        store.add(Subscription(name: "Far", price: 5, anchorDate: utc.date(byAdding: .day, value: 9, to: now)!, groupID: group.id))
        store.add(Subscription(name: "Paused", price: 5, anchorDate: now, groupID: group.id, status: .paused))

        #expect(vm.items.map(\.subscription.name) == ["Soon", "Far"])
    }

    @Test func theOwnerCannotBeRemoved() throws {
        let (vm, store, group) = try make()
        let owner = try #require(store.owner(of: group))
        let anna = try #require(vm.addMember(named: "Anna", isKid: false))

        #expect(!vm.canRemove(owner))
        #expect(vm.canRemove(anna))
        vm.remove(owner)
        #expect(vm.memberRows.count == 2)
        vm.remove(anna)
        #expect(vm.memberRows.map(\.member.name) == ["Sam"])
    }

    @Test func renamesTheGroupAndItsPeople() throws {
        let (vm, _, _) = try make()
        let anna = try #require(vm.addMember(named: "Anna", isKid: false))

        vm.rename(to: "Home")
        vm.rename(anna, to: "Anya")

        #expect(vm.title == "Home")
        #expect(vm.memberRows.map(\.member.name) == ["Sam", "Anya"])
    }

    @Test func deletingTheGroupEndsTheScreen() throws {
        let (vm, store, _) = try make()
        #expect(!vm.isGone)

        vm.delete()

        #expect(vm.isGone)
        #expect(store.groups.isEmpty)
        #expect(vm.memberRows.isEmpty)
        #expect(vm.items.isEmpty)
    }
}

@MainActor
@Suite("Scopes in the subscription list")
struct SubscriptionScopeTests {
    private let now = day(2025, 5, 10)

    private func make() throws -> (SubscriptionsViewModel, AppStore, SubscriptionGroup) {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        let group = try #require(store.createGroup(named: "Family"))
        store.add(Subscription(name: "Mine", price: 10, anchorDate: utc.date(byAdding: .day, value: 1, to: now)!, category: .music))
        store.add(Subscription(name: "Shared", price: 20, anchorDate: utc.date(byAdding: .day, value: 2, to: now)!, category: .video, groupID: group.id))
        let vm = SubscriptionsViewModel(store: store, now: { day(2025, 5, 10) }, calendar: utc)
        return (vm, store, group)
    }

    @Test func scopeButtonsAppearOnlyOnceAGroupExists() throws {
        let alone = SubscriptionsViewModel(store: AppStore(subscriptions: [], members: [], groups: []))
        #expect(!alone.showsScopes)

        let (vm, _, _) = try make()
        #expect(vm.showsScopes)
    }

    @Test func filtersByMineAndByGroup() throws {
        let (vm, _, group) = try make()
        #expect(vm.items.map(\.subscription.name) == ["Mine", "Shared"])

        vm.scope = .mine
        #expect(vm.items.map(\.subscription.name) == ["Mine"])

        vm.scope = .group(group.id)
        #expect(vm.items.map(\.subscription.name) == ["Shared"])
    }

    @Test func summaryAndCategoriesFollowTheScope() throws {
        let (vm, _, group) = try make()
        #expect(vm.categories == [.video, .music])

        vm.scope = .group(group.id)

        #expect(vm.categories == [.video])
        #expect(vm.summary == "\(Decimal(20).asCurrency("USD")) per month · 1 subscription")
    }

    @Test func aDeletedGroupFallsBackToEverything() throws {
        let (vm, store, group) = try make()
        vm.scope = .group(group.id)

        store.deleteGroup(group)

        #expect(vm.isSelected(scope: .all))
        #expect(vm.items.count == 2)
    }
}

@MainActor
@Suite("Sharing from the detail screen")
struct DetailSharingTests {
    private let now = day(2025, 5, 10)

    private func make() throws -> (SubscriptionDetailViewModel, AppStore, SubscriptionGroup) {
        let store = AppStore(subscriptions: [], members: [], groups: [])
        store.rename(to: "Sam")
        let group = try #require(store.createGroup(named: "Family"))
        let sub = makeSubscription("Netflix", in: 3, from: now)
        store.add(sub)
        let vm = SubscriptionDetailViewModel(subscriptionID: sub.id, store: store, now: { day(2025, 5, 10) }, calendar: utc)
        return (vm, store, group)
    }

    @Test func startsPrivate() throws {
        let (vm, _, group) = try make()
        #expect(vm.group == nil)
        #expect(vm.groupTitle == "Private")
        #expect(vm.groupOptions == [group])
        #expect(vm.payerOptions.isEmpty)
    }

    @Test func sharingWithAGroupOffersItsPeopleAsPayers() throws {
        let (vm, store, group) = try make()
        let anna = try #require(store.addMember(named: "Anna", isKid: false, to: group))

        vm.setGroup(group.id)

        #expect(vm.groupTitle == "Family")
        #expect(vm.payerOptions.map(\.name) == ["Sam", "Anna"])
        #expect(vm.memberName == "Sam")

        vm.setPayer(anna.id)
        #expect(vm.memberName == "Anna")
    }

    @Test func makingItPrivateAgainClearsThePayer() throws {
        let (vm, _, group) = try make()
        vm.setGroup(group.id)

        vm.setGroup(nil)

        #expect(vm.groupTitle == "Private")
        #expect(vm.memberName == nil)
    }
}
