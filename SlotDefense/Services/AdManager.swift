import AppTrackingTransparency
import GoogleMobileAds
import UserMessagingPlatform
import SwiftUI
import UIKit

/// AdMob 광고: 동의(UMP) → SDK 시작 → 보상형·전면 프리로드, 빈도 제한·쿨다운을 한곳에서 관리한다.
/// 광고를 못 불러오면 버튼을 숨기고(isRewardedReady = false) 절대 기다리게 하지 않는다.
@MainActor
final class AdManager: NSObject, ObservableObject {
    static let shared = AdManager()

    /// 전면 광고 규칙 (계획서 3.1)
    enum Policy {
        static let interstitialFreeStages = 3
        static let interstitialEvery = 3
        static let interstitialMinInterval: TimeInterval = 120
        static let skipAfterRewarded: TimeInterval = 60
    }

    @Published private(set) var isRewardedReady = false
    @Published private(set) var canRequestAds = false
    @Published private(set) var privacyOptionsRequired = false
    /// 광고 제거 구매자 (전면·배너 없음)
    @Published var adsRemoved = false
    /// 스크린샷·UI 테스트 모드에서는 광고를 아예 쓰지 않는다
    var disabled = false

    private var rewarded: RewardedAd?
    private var interstitial: InterstitialAd?
    private var started = false
    private var loadingRewarded = false
    private var loadingInterstitial = false
    private var rewardedRetry: TimeInterval = 2
    private var rewardEarned = false
    private var rewardedCompletion: ((Bool) -> Void)?
    private var interstitialCompletion: (() -> Void)?
    private var gamesSinceInterstitial = 0
    private var lastInterstitial: Date = .distantPast
    private var lastRewarded: Date = .distantPast

    private func id(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String) ?? ""
    }

    // MARK: - 시작

    /// 앱 시작 시: 동의 정보 갱신 → 필요하면 UMP 동의 양식(EEA/UK) → 앱 추적 투명성(ATT) 요청 → SDK 시작.
    /// ATT 는 광고 SDK 가 어떤 데이터도 모으기 전에, 첫 실행 직후 묻는다 (App Review 2.1).
    func start() {
        guard !disabled else { return }
        let parameters = RequestParameters()
        ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                ConsentForm.loadAndPresentIfRequired(from: UIApplication.shared.topViewController) { [weak self] _ in
                    Task { @MainActor in self?.consentFinished() }
                }
            }
        }
        // 이전 실행에서 이미 동의했고 ATT 도 답했다면 바로 시작
        if ConsentInformation.shared.canRequestAds,
           ATTrackingManager.trackingAuthorizationStatus != .notDetermined {
            startSDK()
        }
    }

    private func consentFinished() {
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        requestTrackingAuthorization { [weak self] in
            guard let self else { return }
            if ConsentInformation.shared.canRequestAds { self.startSDK() }
        }
    }

    private func startSDK() {
        canRequestAds = true
        guard !started else { return }
        started = true
        MobileAds.shared.start { [weak self] _ in
            Task { @MainActor in
                self?.loadRewarded()
                self?.loadInterstitial()
            }
        }
    }

    /// 설정 화면의 "개인정보 옵션" (EEA/UK)
    func presentPrivacyOptions() {
        ConsentForm.presentPrivacyOptionsForm(from: UIApplication.shared.topViewController) { [weak self] _ in
            Task { @MainActor in self?.consentFinished() }
        }
    }

    private var trackingRequested = false
    private var trackingWaiters: [() -> Void] = []

    /// 앱 추적 투명성 요청. 앱이 활성 상태일 때만 팝업이 뜨므로 활성화를 기다렸다가 묻는다.
    func requestTrackingAuthorization(completion: @escaping () -> Void) {
        guard !disabled, ATTrackingManager.trackingAuthorizationStatus == .notDetermined else {
            completion()
            return
        }
        trackingWaiters.append(completion)
        guard !trackingRequested else { return }
        trackingRequested = true
        askTracking(attempt: 0)
    }

    private func askTracking(attempt: Int) {
        whenActive { [weak self] in
            // 화면이 막 뜬 직후·다른 팝업이 닫힌 직후에는 무시될 수 있어 잠깐 기다린다
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                ATTrackingManager.requestTrackingAuthorization { status in
                    DispatchQueue.main.async {
                        guard let self else { return }
                        // 앱이 비활성이라 팝업이 안 떴으면(.notDetermined) 다시 활성화될 때 한 번 더 묻는다
                        if status == .notDetermined, attempt < 2 {
                            self.askTracking(attempt: attempt + 1)
                            return
                        }
                        let waiters = self.trackingWaiters
                        self.trackingWaiters = []
                        waiters.forEach { $0() }
                    }
                }
            }
        }
    }

    private var activeObserver: NSObjectProtocol?

    private func whenActive(_ action: @escaping () -> Void) {
        if UIApplication.shared.applicationState == .active {
            action()
            return
        }
        activeObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, let observer = self.activeObserver else { return }
                NotificationCenter.default.removeObserver(observer)
                self.activeObserver = nil
                action()
            }
        }
    }

    // MARK: - 보상형

    private func loadRewarded() {
        guard canRequestAds, !disabled, rewarded == nil, !loadingRewarded else { return }
        loadingRewarded = true
        RewardedAd.load(with: id("AdMobRewardedID"), request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                guard let self else { return }
                self.loadingRewarded = false
                if let ad {
                    ad.fullScreenContentDelegate = self
                    self.rewarded = ad
                    self.isRewardedReady = true
                    self.rewardedRetry = 2
                } else {
                    self.isRewardedReady = false
                    // 점점 늦게 다시 시도 (최대 2분)
                    let delay = self.rewardedRetry
                    self.rewardedRetry = min(120, self.rewardedRetry * 2)
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.loadRewarded() }
                }
            }
        }
    }

    /// 보상형 광고를 보여 준다. 끝까지 보면 completion(true).
    func showRewarded(completion: @escaping (Bool) -> Void) {
        guard !disabled, let ad = rewarded, let root = UIApplication.shared.topViewController else {
            completion(false)
            loadRewarded()
            return
        }
        rewardEarned = false
        rewardedCompletion = completion
        rewarded = nil
        isRewardedReady = false
        AudioManager.shared.pauseMusic()
        ad.present(from: root) { [weak self] in
            self?.rewardEarned = true
            Analytics.signal("ad.rewarded")
        }
    }

    // MARK: - 전면

    private func loadInterstitial() {
        guard canRequestAds, !disabled, !adsRemoved, interstitial == nil, !loadingInterstitial else { return }
        loadingInterstitial = true
        InterstitialAd.load(with: id("AdMobInterstitialID"), request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                guard let self else { return }
                self.loadingInterstitial = false
                if let ad {
                    ad.fullScreenContentDelegate = self
                    self.interstitial = ad
                } else {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in self?.loadInterstitial() }
                }
            }
        }
    }

    /// 스테이지가 끝날 때마다 호출. 규칙에 맞을 때만 전면 광고를 보여 주고, 끝나면 completion.
    /// - Parameter clearedStages: 지금까지 클리어한 캠페인 스테이지 수
    func stageFinished(clearedStages: Int, completion: @escaping () -> Void) {
        gamesSinceInterstitial += 1
        let now = Date()
        let allowed = !disabled && !adsRemoved
            && clearedStages > Policy.interstitialFreeStages
            && gamesSinceInterstitial >= Policy.interstitialEvery
            && now.timeIntervalSince(lastInterstitial) >= Policy.interstitialMinInterval
            && now.timeIntervalSince(lastRewarded) >= Policy.skipAfterRewarded
        guard allowed, let ad = interstitial, let root = UIApplication.shared.topViewController else {
            completion()
            return
        }
        gamesSinceInterstitial = 0
        lastInterstitial = now
        interstitial = nil
        interstitialCompletion = completion
        AudioManager.shared.pauseMusic()
        ad.present(from: root)
    }

    func purchaseChanged(adsRemoved: Bool) {
        self.adsRemoved = adsRemoved
        if adsRemoved { interstitial = nil } else { loadInterstitial() }
    }

    var bannerUnitID: String { id("AdMobBannerID") }
    var showsBanner: Bool { !disabled && !adsRemoved && canRequestAds }
}

extension AdManager: FullScreenContentDelegate {
    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in self.finishPresentation(ad) }
    }

    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in
            self.rewardEarned = false
            self.finishPresentation(ad)
        }
    }

    private func finishPresentation(_ ad: FullScreenPresentingAd) {
        AudioManager.shared.resumeMusic()
        if ad is RewardedAd {
            lastRewarded = Date()
            let completion = rewardedCompletion
            rewardedCompletion = nil
            let earned = rewardEarned
            rewardEarned = false
            loadRewarded()
            completion?(earned)
        } else {
            let completion = interstitialCompletion
            interstitialCompletion = nil
            loadInterstitial()
            completion?()
        }
    }
}

/// 로비·강화 화면 하단 적응형 배너. 전투 중에는 절대 쓰지 않는다.
struct BannerAdView: View {
    @ObservedObject private var ads = AdManager.shared
    @State private var loaded = false

    var body: some View {
        GeometryReader { proxy in
            if ads.showsBanner {
                BannerRepresentable(width: proxy.size.width, unitID: ads.bannerUnitID, loaded: $loaded)
                    .frame(width: proxy.size.width, height: loaded ? bannerHeight(proxy.size.width) : 0)
            }
        }
        .frame(height: ads.showsBanner && loaded ? bannerHeight(UIScreen.main.bounds.width) : 0)
    }

    private func bannerHeight(_ width: CGFloat) -> CGFloat {
        largeAnchoredAdaptiveBanner(width: width).size.height
    }
}

private struct BannerRepresentable: UIViewRepresentable {
    let width: CGFloat
    let unitID: String
    @Binding var loaded: Bool

    func makeCoordinator() -> Coordinator { Coordinator(loaded: $loaded) }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: largeAnchoredAdaptiveBanner(width: width))
        banner.adUnitID = unitID
        banner.rootViewController = UIApplication.shared.topViewController
        banner.delegate = context.coordinator
        banner.load(Request())
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}

    final class Coordinator: NSObject, BannerViewDelegate {
        var loaded: Binding<Bool>
        init(loaded: Binding<Bool>) { self.loaded = loaded }

        func bannerViewDidReceiveAd(_ bannerView: BannerView) { loaded.wrappedValue = true }
        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) { loaded.wrappedValue = false }
    }
}
