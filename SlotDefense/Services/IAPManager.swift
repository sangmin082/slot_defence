import StoreKit

/// StoreKit 2: 광고 제거(비소모성) 구매·복원
@MainActor
final class IAPManager: ObservableObject {
    static let shared = IAPManager()
    static let removeAdsID = "com.slotdefense.game.no_ads"

    @Published private(set) var removeAdsProduct: Product?
    @Published private(set) var adsRemoved = false
    @Published private(set) var isPurchasing = false
    @Published var message: String?

    /// 구매 상태가 바뀌면 AppState 에 알린다
    var onEntitlementChange: ((Bool) -> Void)?
    private var updates: Task<Void, Never>?

    func start(cachedAdsRemoved: Bool) {
        adsRemoved = cachedAdsRemoved
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                    await self?.refreshEntitlements()
                }
            }
        }
        Task {
            await loadProducts()
            await refreshEntitlements()
        }
    }

    func loadProducts() async {
        do {
            removeAdsProduct = try await Product.products(for: [Self.removeAdsID]).first
        } catch {
            removeAdsProduct = nil
        }
    }

    func refreshEntitlements() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.productID == Self.removeAdsID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        setAdsRemoved(owned)
    }

    private func setAdsRemoved(_ value: Bool) {
        adsRemoved = value
        onEntitlementChange?(value)
    }

    func buyRemoveAds() async {
        if removeAdsProduct == nil { await loadProducts() }
        guard let product = removeAdsProduct else {
            message = String(localized: "스토어에 연결할 수 없어요. 잠시 후 다시 시도해 주세요.")
            return
        }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let transaction) = verification {
                    await transaction.finish()
                    setAdsRemoved(true)
                    Analytics.signal("iap.purchased", ["product": product.id])
                    message = String(localized: "광고가 제거되었어요. 감사합니다!")
                } else {
                    message = String(localized: "구매를 확인하지 못했어요.")
                }
            case .pending:
                message = String(localized: "구매 승인을 기다리고 있어요.")
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = String(localized: "구매에 실패했어요. 다시 시도해 주세요.")
        }
    }

    func restore() async {
        isPurchasing = true
        defer { isPurchasing = false }
        try? await AppStore.sync()
        await refreshEntitlements()
        message = adsRemoved ? String(localized: "구매가 복원되었어요.") : String(localized: "복원할 구매 내역이 없어요.")
    }
}
