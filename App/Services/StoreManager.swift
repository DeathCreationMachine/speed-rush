import Foundation
import StoreKit
import RevenueCat
import SpeedRushCore

/// Real StoreKit 2 purchases with JWS verification, a transaction listener, restore, and
/// RevenueCat running in observer mode for revenue analytics (no behaviour change).
@MainActor
final class StoreManager: ObservableObject {
    static let revenueCatKey = "appl_qAmnHpEiMHgmurBWDdxUdpFgzgK"
    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var loading = false
    @Published var busyProduct: String? = nil
    @Published var message: StoreMessage? = nil

    struct StoreMessage: Identifiable, Equatable {
        let id = UUID()
        let title: String
        let body: String
        let success: Bool
    }

    /// Called with (productID, transactionID, isRestore). Returns true if new currency was granted.
    var grant: ((String, UInt64, Bool) -> Bool)?
    var revoke: ((String) -> Void)?
    private var updates: Task<Void, Never>?

    func start() {
        Purchases.logLevel = .warn
        Purchases.configure(with: Configuration.Builder(withAPIKey: Self.revenueCatKey)
            .with(purchasesAreCompletedBy: .myApp, storeKitVersion: .storeKit2)
            .build())
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                await self?.handle(result, isRestore: false)
            }
        }
        Task { await loadProducts(); await refreshEntitlements() }
    }

    func loadProducts() async {
        loading = true
        defer { loading = false }
        do {
            let list = try await Product.products(for: Products.identifiers)
            var map: [String: Product] = [:]
            for p in list { map[p.id] = p }
            products = map
        } catch {
            products = [:]
        }
    }

    func price(_ id: String) -> String? { products[id]?.displayPrice }

    func buy(_ id: String) async {
        guard let product = products[id] else {
            message = .init(title: L("store.unavailable.t", "Store unavailable"), body: L("store.unavailable.b", "Couldn't reach the App Store. Check your connection and try again."), success: false)
            await loadProducts()
            return
        }
        busyProduct = id
        defer { busyProduct = nil }
        Analytics.track("purchase_start", ["product": id])
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                await handle(verification, isRestore: false)
                _ = try? await Purchases.shared.syncPurchases()
            case .userCancelled:
                Analytics.track("purchase_cancelled", ["product": id])
            case .pending:
                message = .init(title: L("store.pending.t", "Purchase pending"), body: L("store.pending.b", "Your purchase is waiting for approval. It will be added automatically once approved."), success: false)
            @unknown default:
                break
            }
        } catch {
            Analytics.track("purchase_failed", ["product": id, "error": String(describing: type(of: error))])
            message = .init(title: L("store.failed.t", "Purchase failed"), body: L("store.failed.b", "The purchase didn't go through and you were not charged. Please try again."), success: false)
        }
    }

    func restore() async {
        busyProduct = "restore"
        defer { busyProduct = nil }
        do { try await AppStore.sync() } catch { }
        let count = await refreshEntitlements()
        _ = try? await Purchases.shared.restorePurchases()
        message = count > 0
            ? .init(title: L("store.restored.t", "Purchases restored"), body: L("store.restored.b", "Your purchases are back on this device."), success: true)
            : .init(title: L("store.none.t", "Nothing to restore"), body: L("store.none.b", "We didn't find any previous purchases for this Apple Account."), success: false)
        Analytics.track("restore", ["count": count])
    }

    /// Re-applies every non-consumable the player owns (and revokes refunded ones).
    @discardableResult
    func refreshEntitlements() async -> Int {
        var count = 0
        var owned = Set<String>()
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let t) = result else { continue }
            if t.revocationDate == nil {
                owned.insert(t.productID)
                _ = grant?(t.productID, t.id, true)
                count += 1
            }
        }
        for p in Products.all where p.kind == .nonConsumable && !owned.contains(p.id) { revoke?(p.id) }
        return count
    }

    private func handle(_ result: StoreKit.VerificationResult<StoreKit.Transaction>, isRestore: Bool) async {
        switch result {
        case .verified(let t):
            if t.revocationDate != nil {
                revoke?(t.productID)
            } else {
                let fresh = grant?(t.productID, t.id, isRestore) ?? false
                if fresh || Products.info(t.productID)?.kind == .nonConsumable {
                    let name = Products.info(t.productID).map { L($0.titleKey, $0.fallbackTitle) } ?? t.productID
                    message = .init(title: L("store.thanks.t", "Purchase complete"), body: L("store.thanks.b", "%@ has been added to your account.", name), success: true)
                    let price = products[t.productID].map { NSDecimalNumber(decimal: $0.price).doubleValue } ?? 0
                    Analytics.track("purchase_success", ["product": t.productID, "revenue": price, "currency": products[t.productID]?.priceFormatStyle.currencyCode ?? ""])
                    Haptics.success()
                    AudioManager.shared.play("reward")
                }
            }
            await t.finish()
        case .unverified(let t, _):
            // Never grant unverified transactions.
            Analytics.track("purchase_unverified", ["product": t.productID])
            message = .init(title: L("store.failed.t", "Purchase failed"), body: L("store.unverified.b", "We couldn't verify this purchase with Apple, so nothing was added."), success: false)
        }
    }
}
