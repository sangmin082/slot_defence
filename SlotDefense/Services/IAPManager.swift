import StoreKit

/// StoreKit 2: 비소모성 상품 구매·복원 — 광고 제거, 스킨 팩(꾸미기 전용).
/// 보석·스핀은 현금으로 팔지 않는다.
@MainActor
final class IAPManager: ObservableObject {
    static let shared = IAPManager()
    static let removeAdsID = "com.slotdefense.game.no_ads"
    static let skinPackID = "com.slotdefense.game.skin_pack_1"
    static let allIDs = [removeAdsID, skinPackID]

    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var owned: Set<String> = []
    @Published private(set) var isPurchasing = false
    @Published var message: String?

    var removeAdsProduct: Product? { products[Self.removeAdsID] }
    var skinPackProduct: Product? { products[Self.skinPackID] }
    var adsRemoved: Bool { owned.contains(Self.removeAdsID) }

    /// 가지고 있는 상품이 바뀌면 AppState 에 알린다
    var onEntitlementChange: ((Set<String>) -> Void)?
    private var updates: Task<Void, Never>?

    func start(cachedAdsRemoved: Bool) {
        if cachedAdsRemoved { owned.insert(Self.removeAdsID) }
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
            let list = try await Product.products(for: Self.allIDs)
            products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        } catch {
            products = [:]
        }
    }

    func refreshEntitlements() async {
        var current: Set<String> = []
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result, transaction.revocationDate == nil {
                current.insert(transaction.productID)
            }
        }
        owned = current
        onEntitlementChange?(current)
    }

    func buyRemoveAds() async {
        await buy(Self.removeAdsID, done: String(localized: "광고가 제거되었어요. 감사합니다!"))
    }

    func buySkinPack() async {
        await buy(Self.skinPackID, done: String(localized: "스킨 팩을 받았어요. 감사합니다!"))
    }

    private func buy(_ id: String, done: String) async {
        if products[id] == nil { await loadProducts() }
        guard let product = products[id] else {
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
                    owned.insert(id)
                    onEntitlementChange?(owned)
                    Analytics.signal("iap.purchased", ["product": id])
                    message = done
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
        message = owned.isEmpty ? String(localized: "복원할 구매 내역이 없어요.") : String(localized: "구매가 복원되었어요.")
    }
}
