import Foundation
import Observation

@MainActor
@Observable
final class ImportConfirmationViewModel {
    private(set) var candidates: [ImportCandidate]
    private(set) var selection: Set<ImportCandidate.ID>
    /// Where the imported rows go. `nil` keeps them private.
    private(set) var groupID: SubscriptionGroup.ID?
    var assignee: Member.ID?

    private let store: AppStore

    init(candidates: [ImportCandidate], store: AppStore) {
        self.candidates = candidates
        self.store = store
        // Confident, current rows start checked. Expired, unreadable and already-added ones do not.
        self.selection = Set(candidates.filter {
            !$0.isExpired && !$0.needsReview && !ImportMatching.isAlreadyAdded($0, in: store.subscriptions)
        }.map(\.id))
    }

    var groups: [SubscriptionGroup] { store.groups }

    /// Picks the group (or `nil` for private). The payer becomes the group's owner.
    func selectGroup(_ id: SubscriptionGroup.ID?) {
        guard id != groupID else { return }
        groupID = id
        assignee = group.flatMap { store.owner(of: $0)?.id }
    }
    private var group: SubscriptionGroup? { store.groups.first { $0.id == groupID } }

    /// Who can pay: the people of the chosen group. Empty when the rows stay private.
    var members: [Member] { group.map { store.members(in: $0) } ?? [] }

    var title: String {
        String(localized: "Found \(candidates.count) subscriptions")
    }

    var chosen: [ImportCandidate] {
        candidates.filter { selection.contains($0.id) }
    }

    var canAdd: Bool { !chosen.isEmpty }

    var addButtonTitle: String {
        let count = chosen.count
        if count == 0 { return String(localized: "Nothing selected") }
        return String(localized: "Add \(count) subscriptions")
    }

    /// Shown when the free plan has fewer free slots than rows chosen.
    var limitNotice: String? {
        guard let remaining = store.remainingSubscriptionSlots, chosen.count > remaining else { return nil }
        return String(localized: "The free plan has room for \(remaining) more. Only the first \(remaining) will be added; Pro removes the limit.")
    }

    func isSelected(_ candidate: ImportCandidate) -> Bool {
        selection.contains(candidate.id)
    }

    /// Already in the list with the same name and price, so adding it again would duplicate it.
    func isAlreadyAdded(_ candidate: ImportCandidate) -> Bool {
        ImportMatching.isAlreadyAdded(candidate, in: store.subscriptions)
    }

    /// Rows without a price and rows already in the list cannot be selected.
    func toggle(_ candidate: ImportCandidate) {
        guard !candidate.needsReview, !isAlreadyAdded(candidate) else { return }
        if selection.contains(candidate.id) {
            selection.remove(candidate.id)
        } else {
            selection.insert(candidate.id)
        }
    }

    /// Fills in a price the screenshot did not show. A valid price also selects the row.
    /// Returns the error text, or nil on success.
    @discardableResult
    func setPrice(_ text: String, for candidate: ImportCandidate) -> String? {
        let input = PriceInput(text)
        guard case .valid(let value) = input else { return input.message }
        guard let index = candidates.firstIndex(where: { $0.id == candidate.id }) else { return nil }

        candidates[index].price = value
        if !candidates[index].isExpired, !isAlreadyAdded(candidates[index]) {
            selection.insert(candidate.id)
        }
        return nil
    }

    /// Adds the chosen rows to the store, assigned to the selected member.
    func confirm() {
        guard canAdd else { return }
        let member = members.first { $0.id == assignee } ?? group.flatMap { store.owner(of: $0) }
        store.add(chosen, group: group, member: member)
    }
}
