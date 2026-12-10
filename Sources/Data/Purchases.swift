import Foundation
import StoreKit

/// Renew Pro through StoreKit 2: loads the products, buys, restores and follows transactions.
@MainActor
@Observable
final class Purchases {
    static let productIDs = ["renew.pro.yearly", "renew.pro.monthly", "renew.pro.lifetime"]

    enum PurchaseResult: Equatable { case purchased, pending, cancelled, failed(String) }

    private(set) var products: [Product] = []
    private(set) var isLoading = false
    private(set) var loadFailed = false
    /// The product that gives Pro now, if any.
    private(set) var activeProductID: String?

    private let status: ProStatusStore
    private let onChange: (Bool) -> Void
    @ObservationIgnored private var updates: Task<Void, Never>?

    init(status: ProStatusStore, onChange: @escaping (Bool) -> Void) {
        self.status = status
        self.onChange = onChange
    }

    /// Starts listening for transactions made elsewhere (renewals, Ask to Buy, other devices) and loads products.
    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await update in Transaction.updates {
                    if case .verified(let transaction) = update { await transaction.finish() }
                    await self?.refreshEntitlements()
                }
            }
        }
        await refreshEntitlements()
        await loadProducts()
    }

    func loadProducts() async {
        guard products.isEmpty, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let loaded = try await Product.products(for: Self.productIDs)
            products = loaded.sorted { Self.order($0.id) < Self.order($1.id) }
            loadFailed = products.isEmpty
        } catch {
            loadFailed = true
        }
    }

    func purchase(_ product: Product) async -> PurchaseResult {
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refreshEntitlements()
                return .purchased
            case .success(.unverified):
                return .failed(String(localized: "The App Store could not confirm this purchase."))
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .cancelled
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Asks the App Store for this Apple Account's purchases again.
    func restore() async -> Bool {
        try? await StoreKit.AppStore.sync()
        await refreshEntitlements()
        return activeProductID != nil
    }

    func refreshEntitlements() async {
        var active: String?
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement, Self.productIDs.contains(transaction.productID),
                  transaction.revocationDate == nil else { continue }
            if active == nil || transaction.productType == .nonConsumable { active = transaction.productID }
        }
        activeProductID = active
        status.purchased = active != nil
        onChange(status.isPro)
    }

    var isLifetime: Bool { activeProductID == "renew.pro.lifetime" }

    private static func order(_ id: String) -> Int { productIDs.firstIndex(of: id) ?? productIDs.count }
}
