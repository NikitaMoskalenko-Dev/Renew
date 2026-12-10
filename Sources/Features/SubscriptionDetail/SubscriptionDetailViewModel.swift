import Foundation
import Observation

@MainActor
@Observable
final class SubscriptionDetailViewModel {
    /// Actions that need the user to confirm first.
    enum Confirmation: Identifiable {
        case cancel, delete
        var id: Self { self }
    }

    /// A way to reach the place where the subscription can really be changed.
    struct ManageLink: Equatable {
        let title: String
        let url: URL
        let note: String?
    }

    let subscriptionID: Subscription.ID
    var confirmation: Confirmation?

    private let store: AppStore
    private let catalog: ServiceCatalog
    private let nowProvider: @MainActor () -> Date
    private let calendar: Calendar

    init(
        subscriptionID: Subscription.ID,
        store: AppStore,
        catalog: ServiceCatalog = .bundled,
        now: @escaping @MainActor () -> Date = { Date.now },
        calendar: Calendar = .current
    ) {
        self.subscriptionID = subscriptionID
        self.store = store
        self.catalog = catalog
        self.nowProvider = now
        self.calendar = calendar
    }

    /// Always the latest version from the store, `nil` once it has been deleted.
    var subscription: Subscription? { store.subscription(id: subscriptionID) }

    var isGone: Bool { subscription == nil }

    // MARK: Display

    var priceText: String {
        guard let subscription else { return "" }
        return "\(subscription.price.asCurrency(subscription.currency)) \(subscription.period.perLabel)"
    }

    var statusText: String {
        subscription?.status.title ?? ""
    }

    /// Only active subscriptions have an upcoming charge.
    var nextChargeText: String? {
        guard let subscription, subscription.status == .active else { return nil }
        let now = nowProvider()
        let next = subscription.nextCharge(onOrAfter: now, calendar: calendar)
        let when = ChargeLabel.text(for: next, now: now, calendar: calendar)
        return "\(when) · \(next.formatted(.dateTime.month(.abbreviated).day()))"
    }

    /// "Free trial until 12 Jan" while a trial runs.
    var trialText: String? {
        guard let subscription, subscription.status == .active, subscription.isInTrial(on: nowProvider(), calendar: calendar),
              let end = subscription.trialEndDate else { return nil }
        return String(localized: "Free trial until \(end.formatted(.dateTime.month(.abbreviated).day()))")
    }

    var note: String? {
        guard let note = subscription?.note.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else { return nil }
        return note
    }

    var memberName: String? {
        subscription.flatMap { store.memberName(for: $0) }
    }

    // MARK: Sharing

    /// Groups the subscription can be shared with. Empty until the user creates one.
    var groupOptions: [SubscriptionGroup] { store.groups }

    var group: SubscriptionGroup? { subscription.flatMap { store.group(for: $0) } }

    /// "Private" or the group's name.
    var groupTitle: String { group?.name ?? String(localized: "Private") }

    /// Who can pay for it: the people of the chosen group.
    var payerOptions: [Member] { group.map { store.members(in: $0) } ?? [] }

    func setGroup(_ id: SubscriptionGroup.ID?) {
        guard let subscription else { return }
        store.assign(subscription, to: store.groups.first { $0.id == id })
    }

    func setPayer(_ id: Member.ID?) {
        guard let subscription else { return }
        store.setPayer(payerOptions.first { $0.id == id }, for: subscription)
    }

    // MARK: Which actions make sense

    var canPause: Bool { subscription?.status == .active }
    var canResume: Bool { subscription.map { $0.status != .active } ?? false }
    var canCancel: Bool { subscription.map { $0.status != .cancelled } ?? false }

    var pauseTitle: String { String(localized: "Pause tracking") }

    var resumeTitle: String {
        subscription?.status == .cancelled ? String(localized: "Reactivate") : String(localized: "Resume tracking")
    }

    var cancelTitle: String { String(localized: "Mark as cancelled") }

    /// The provider's account page when known, otherwise the App Store subscriptions page.
    var manageLink: ManageLink? {
        guard let subscription else { return nil }
        if let url = ProviderLinks.manageURL(for: subscription, catalog: catalog) {
            return ManageLink(title: String(localized: "Manage on \(subscription.name)"), url: url, note: nil)
        }
        return ManageLink(
            title: String(localized: "Open Apple subscriptions"),
            url: ProviderLinks.appleSubscriptions,
            note: String(localized: "Use this if you subscribed through the App Store. Otherwise manage it with the provider directly.")
        )
    }

    /// Shown under the buttons so nobody thinks these actions touch the real subscription.
    var trackingNote: String {
        String(localized: "Pause, mark as cancelled and delete only change what Renew tracks. They do not stop charges. To stop being charged, manage the subscription with the provider.")
    }

    // MARK: Actions

    func pause() {
        guard canPause, let subscription else { return }
        store.setStatus(.paused, for: subscription)
    }

    func resume() {
        guard canResume, let subscription else { return }
        store.setStatus(.active, for: subscription)
    }

    /// Cancel and delete ask first. Calling this only opens the confirmation.
    func request(_ confirmation: Confirmation) {
        switch confirmation {
        case .cancel where !canCancel: return
        default: break
        }
        self.confirmation = confirmation
    }

    /// Carries out whatever is currently being confirmed.
    func confirm() {
        guard let subscription, let pending = confirmation else {
            confirmation = nil
            return
        }
        confirmation = nil
        switch pending {
        case .cancel: store.setStatus(.cancelled, for: subscription)
        case .delete: store.delete(subscription)
        }
    }

    // MARK: Confirmation texts

    var confirmationTitle: String {
        let name = subscription?.name ?? String(localized: "this subscription")
        switch confirmation {
        case .cancel: return String(localized: "Mark \(name) as cancelled?")
        case .delete: return String(localized: "Delete \(name)?")
        case nil: return ""
        }
    }

    var confirmationMessage: String {
        switch confirmation {
        case .cancel:
            return String(localized: "This only changes Renew: it takes the subscription out of your totals. It does not cancel anything with the provider, so you will still be charged until you cancel there.")
        case .delete:
            return String(localized: "This removes it from Renew. It can't be undone.")
        case nil:
            return ""
        }
    }

    var confirmButtonTitle: String {
        switch confirmation {
        case .cancel: cancelTitle
        case .delete: String(localized: "Delete")
        case nil: ""
        }
    }
}
