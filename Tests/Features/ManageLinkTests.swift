import Foundation
import Testing
@testable import Renew

@Suite("Provider links")
struct ProviderLinksTests {
    @Test(arguments: [
        ("Netflix", "netflix.com"),
        ("NETFLIX Premium", "netflix.com"),
        ("Spotify", "spotify.com"),
        ("Adobe Creative Cloud", "account.adobe.com"),
        ("Xbox Game Pass", "account.microsoft.com"),
        ("Disney+", "disneyplus.com"),
        ("The New York Times", "nytimes.com"),
    ])
    func knownServicesGetTheirAccountPage(name: String, host: String) {
        let url = ProviderLinks.accountURL(forName: name)
        #expect(url?.host()?.contains(host) == true)
        #expect(url?.scheme == "https")
    }

    @Test func unknownServicesHaveNoAccountPage() {
        #expect(ProviderLinks.accountURL(forName: "Some Tiny App") == nil)
        #expect(ProviderLinks.accountURL(forName: "") == nil)
    }

    @Test func appleSubscriptionsPageIsAValidHTTPSLink() {
        #expect(ProviderLinks.appleSubscriptions.scheme == "https")
        #expect(ProviderLinks.appleSubscriptions.host() == "apps.apple.com")
    }
}

@MainActor
@Suite("Detail: honest wording and manage link")
struct ManageLinkTests {
    private let now = day(2025, 5, 10)

    private func makeViewModel(name: String, status: SubscriptionStatus = .active) -> SubscriptionDetailViewModel {
        let subscription = makeSubscription(name, in: 3, from: now, status: status)
        let store = AppStore(subscriptions: [subscription], members: [])
        let now = self.now
        return SubscriptionDetailViewModel(subscriptionID: subscription.id, store: store, now: { now }, calendar: utc)
    }

    @Test func knownServiceLinksToItsOwnAccountPage() {
        let link = makeViewModel(name: "Netflix").manageLink
        #expect(link?.title == "Manage on Netflix")
        #expect(link?.url == ProviderLinks.accountURL(forName: "Netflix"))
        #expect(link?.note == nil)
    }

    @Test func unknownServiceFallsBackToAppleSubscriptionsWithAnExplanation() {
        let link = makeViewModel(name: "Some Tiny App").manageLink
        #expect(link?.title == "Open Apple subscriptions")
        #expect(link?.url == ProviderLinks.appleSubscriptions)
        #expect(link?.note?.contains("App Store") == true)
    }

    @Test func manageLinkIsOfferedInEveryStatus() {
        for status in [SubscriptionStatus.active, .paused, .cancelled] {
            #expect(makeViewModel(name: "Netflix", status: status).manageLink != nil)
        }
    }

    @Test func noManageLinkOnceTheSubscriptionIsDeleted() {
        let vm = makeViewModel(name: "Netflix")
        vm.request(.delete)
        vm.confirm()
        #expect(vm.manageLink == nil)
    }

    @Test func buttonsAreNamedForWhatTheyReallyDo() {
        let vm = makeViewModel(name: "Netflix")
        #expect(vm.pauseTitle == "Pause tracking")
        #expect(vm.cancelTitle == "Mark as cancelled")
    }

    @Test func noteStatesThatNothingStopsAtTheProvider() {
        let note = makeViewModel(name: "Netflix").trackingNote
        #expect(note.contains("do not stop charges"))
        #expect(note.contains("provider"))
    }

    @Test func cancelDialogSaysItDoesNotCancelAnythingWithTheProvider() {
        let vm = makeViewModel(name: "Netflix")
        vm.request(.cancel)
        #expect(vm.confirmationMessage.contains("does not cancel anything with the provider"))
    }
}
