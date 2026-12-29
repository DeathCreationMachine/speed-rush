import UIKit
import AppTrackingTransparency
import GoogleMobileAds
import UserMessagingPlatform

/// Google AdMob (test unit IDs until the owner's AdMob account IDs are added).
/// - Consent: UMP form where required, then ATT, only after the first natural break.
/// - Interstitials are only shown when already loaded (never a black screen) and only between runs.
@MainActor
final class AdsManager: NSObject, ObservableObject, FullScreenContentDelegate {
    static let shared = AdsManager()
    // Google's public test IDs. Replace with real AdMob IDs before release.
    static let interstitialUnit = "ca-app-pub-3940256099942544/4411468910"
    static let rewardedUnit = "ca-app-pub-3940256099942544/1712485313"

    @Published private(set) var rewardedReady = false
    @Published private(set) var started = false
    private var interstitial: InterstitialAd?
    private var rewarded: RewardedAd?
    private var rewardHandler: ((Bool) -> Void)?
    private var earned = false
    private var dismissHandler: (() -> Void)?
    private var watchdog: Task<Void, Never>?
    var disabledForTesting = false

    /// Call at a natural break (after the first run), never on first launch.
    func startIfNeeded(from vc: UIViewController?) {
        guard !started, !disabledForTesting else { return }
        let params = RequestParameters()
        ConsentInformation.shared.requestConsentInfoUpdate(with: params) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                if let vc { try? await ConsentForm.loadAndPresentIfRequired(from: vc) }
                await self.requestATT()
                if ConsentInformation.shared.canRequestAds { self.startSDK() }
            }
        }
    }

    private func requestATT() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        try? await Task.sleep(nanoseconds: 400_000_000)
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    private func startSDK() {
        guard !started else { return }
        started = true
        MobileAds.shared.start { [weak self] _ in
            Task { @MainActor in self?.loadInterstitial(); self?.loadRewarded() }
        }
    }

    func showPrivacyOptions(from vc: UIViewController) {
        Task { try? await ConsentForm.presentPrivacyOptionsForm(from: vc) }
    }
    var privacyOptionsRequired: Bool { ConsentInformation.shared.privacyOptionsRequirementStatus == .required }

    private func loadInterstitial() {
        InterstitialAd.load(with: Self.interstitialUnit, request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                self?.interstitial = ad
                ad?.fullScreenContentDelegate = self
            }
        }
    }

    private func loadRewarded() {
        RewardedAd.load(with: Self.rewardedUnit, request: Request()) { [weak self] ad, _ in
            Task { @MainActor in
                self?.rewarded = ad
                ad?.fullScreenContentDelegate = self
                self?.rewardedReady = ad != nil
            }
        }
    }

    var interstitialReady: Bool { interstitial != nil }

    /// Shows an interstitial only if one is loaded. Calls completion either way.
    func showInterstitialIfReady(placement: String, completion: @escaping () -> Void) {
        guard let ad = interstitial, let vc = UIApplication.topViewController() else { completion(); return }
        dismissHandler = completion
        interstitial = nil
        Analytics.track("ad_impression", ["type": "interstitial", "placement": placement])
        ad.present(from: vc)
        armWatchdog()
    }

    /// Rewarded: completion(true) only when the reward was earned.
    func showRewarded(placement: String, completion: @escaping (Bool) -> Void) {
        guard let ad = rewarded, let vc = UIApplication.topViewController() else {
            completion(false)
            if started { loadRewarded() }
            return
        }
        rewarded = nil
        rewardedReady = false
        earned = false
        rewardHandler = completion
        Analytics.track("ad_impression", ["type": "rewarded", "placement": placement])
        ad.present(from: vc) { [weak self] in
            Task { @MainActor in
                self?.earned = true
                Analytics.track("rewarded_complete", ["placement": placement])
            }
        }
        armWatchdog()
    }

    private var presented = false
    private func armWatchdog() {
        presented = false
        watchdog?.cancel()
        // If the ad never appears (no delegate callback), restore the game after 3 seconds.
        watchdog = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, !self.presented else { return }
                self.finish()
            }
        }
    }

    nonisolated func adWillPresentFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in self.presented = true; self.watchdog?.cancel() }
    }

    private func finish() {
        watchdog?.cancel()
        if let h = rewardHandler { rewardHandler = nil; h(earned) }
        if let d = dismissHandler { dismissHandler = nil; d() }
        loadInterstitial()
        loadRewarded()
    }

    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task { @MainActor in self.finish() }
    }

    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        Task { @MainActor in self.finish() }
    }
}

