import Foundation

/// Where a user can actually manage or stop a subscription. Renew itself cannot cancel anything.
///
/// The catalog (`catalog.json`) holds most account pages; this short list is the fallback when it has none.
/// Check every URL before release: providers move these pages.
enum ProviderLinks {
    /// System page listing everything billed through the App Store.
    static let appleSubscriptions = URL(string: "https://apps.apple.com/account/subscriptions")!

    private static let accounts: [(keywords: [String], url: String)] = [
        (["netflix"], "https://www.netflix.com/youraccount"),
        (["spotify"], "https://www.spotify.com/account/overview/"),
        (["adobe"], "https://account.adobe.com/plans"),
        (["xbox", "game pass", "microsoft 365"], "https://account.microsoft.com/services"),
        (["disney"], "https://www.disneyplus.com/account"),
        (["hulu"], "https://secure.hulu.com/account"),
        (["new york times", "nytimes"], "https://myaccount.nytimes.com"),
    ]

    /// The provider's own account page, or `nil` when the service is not in the list.
    static func accountURL(forName name: String) -> URL? {
        let lowered = name.lowercased()
        guard let match = accounts.first(where: { entry in entry.keywords.contains { lowered.contains($0) } }) else {
            return nil
        }
        return URL(string: match.url)
    }

    /// The best page to manage `subscription`: its own link, then its catalog service, then a name match.
    static func manageURL(for subscription: Subscription, catalog: ServiceCatalog) -> URL? {
        let own = subscription.manageURL.trimmingCharacters(in: .whitespaces)
        if !own.isEmpty, let url = URL(string: own.contains("://") ? own : "https://\(own)"), url.host() != nil {
            return url
        }
        if let url = catalog.service(id: subscription.catalogID)?.manageURL { return url }
        if let url = catalog.service(matching: subscription.name)?.manageURL { return url }
        return accountURL(forName: subscription.name)
    }
}
