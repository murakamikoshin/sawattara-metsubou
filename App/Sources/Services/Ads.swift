import AppTrackingTransparency
import GoogleMobileAds
import MetsubouCore
import SwiftUI

/// 広告は3か所だけ。完走画面の任意の動画、完走画面を離れるときの全画面、一覧の画面の下と休憩中のホームのバナー。計っている間と、滅亡の直後には出さない。
/// 出してよいかは AdPolicy が決める。ここは読み込みと表示だけ。
@MainActor
final class Ads: NSObject, FullScreenContentDelegate {
    var onChange: (() -> Void)?
    private(set) var started = false
    private var starting: Task<Void, Never>?
    private var rewarded: RewardedAd?
    private var interstitial: InterstitialAd?
    private var loadedAt: [ObjectIdentifier: Date] = [:]
    private var closed: ((Bool) -> Void)?
    private var earned = false

    /// TestFlight や開発中は、Google のテスト用広告にする。自分で本物の広告を押すと不正な操作とみなされるため
    private static let testing = Bundle.main.appStoreReceiptURL?.lastPathComponent != "receipt"
    private static func unit(_ k: String, test: String) -> String? {
        if testing { return "ca-app-pub-3940256099942544/" + test }
        let v = Bundle.main.object(forInfoDictionaryKey: k) as? String ?? ""
        return v.hasPrefix("ca-app-pub-") ? v : nil
    }
    static let rewardedUnit = unit("AdUnitRewarded", test: "1712485313")
    static let interstitialUnit = unit("AdUnitInterstitial", test: "4411468910")
    static let bannerUnit = unit("AdUnitBanner", test: "2435281174")
    static var configured: Bool { rewardedUnit != nil }

    /// 追跡の許可をもう聞いてあるか。聞くのは最初の広告の直前に1回だけ
    static var asked: Bool { ATTrackingManager.trackingAuthorizationStatus != .notDetermined }

    /// まだ聞いていなくても「動画を見る」は出す(押したときに聞いて、それから読み込む)
    var rewardOffered: Bool { Self.configured && (!Self.asked || rewarded != nil || !started) }

    func start() async {
        guard Self.configured else { return }
        if let starting { return await starting.value }
        let t = Task {
            if !Self.asked {
                for _ in 0..<10 where UIApplication.shared.applicationState != .active { try? await Task.sleep(nanoseconds: 300_000_000) }
                _ = await ATTrackingManager.requestTrackingAuthorization()
            }
            MobileAds.shared.requestConfiguration.maxAdContentRating = .general
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in MobileAds.shared.start { _ in c.resume() } }
            started = true
        }
        starting = t
        await t.value
        await preload()
    }

    func preload() async {
        guard started else { return }
        dropOld()
        async let a: Void = loadRewarded()
        async let b: Void = loadInterstitial()
        _ = await (a, b)
        onChange?()
    }

    private func loadRewarded() async {
        guard rewarded == nil, let u = Self.rewardedUnit else { return }
        rewarded = try? await RewardedAd.load(with: u, request: Request())
        rewarded?.fullScreenContentDelegate = self
        if let r = rewarded { loadedAt[ObjectIdentifier(r)] = Date() }
    }
    private func loadInterstitial() async {
        guard interstitial == nil, let u = Self.interstitialUnit else { return }
        interstitial = try? await InterstitialAd.load(with: u, request: Request())
        interstitial?.fullScreenContentDelegate = self
        if let i = interstitial { loadedAt[ObjectIdentifier(i)] = Date() }
    }
    /// 読み込んで1時間たった広告は使えない
    private func dropOld() {
        func old(_ o: AnyObject?) -> Bool { o.flatMap { loadedAt[ObjectIdentifier($0)] }.map { Date().timeIntervalSince($0) > 3000 } ?? false }
        if old(rewarded) { rewarded = nil }
        if old(interstitial) { interstitial = nil }
        if rewarded == nil && interstitial == nil { loadedAt = [:] }
    }

    /// 最後まで見たら true。用意できなければ nil
    func showRewarded() async -> Bool? {
        await start()
        dropOld()
        if rewarded == nil { await loadRewarded() }
        guard let ad = rewarded, let vc = UIApplication.shared.topViewController else { return nil }
        earned = false
        let r = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            closed = { c.resume(returning: $0) }
            ad.present(from: vc) { [weak self] in self?.earned = true }
        }
        rewarded = nil
        Task { await preload() }
        return r
    }

    /// 用意できていなければ、待たせずに false
    func showInterstitial() async -> Bool {
        dropOld()
        guard let ad = interstitial, let vc = UIApplication.shared.topViewController else { return false }
        _ = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            closed = { c.resume(returning: $0) }
            ad.present(from: vc)
        }
        interstitial = nil
        Task { await preload() }
        return true
    }

    nonisolated func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) { finish(failed: false) }
    nonisolated func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) { finish(failed: true) }

    private nonisolated func finish(failed: Bool) {
        Task { @MainActor in
            // 見終わった知らせが、閉じた直後に遅れて届くことがある
            if !failed, !earned { try? await Task.sleep(nanoseconds: 400_000_000) }
            let c = closed
            closed = nil
            c?(!failed && earned)
        }
    }
}

struct BannerSlot: UIViewRepresentable {
    let width: CGFloat
    static func size(_ w: CGFloat) -> AdSize { currentOrientationAnchoredAdaptiveBanner(width: w) }

    func makeUIView(context: Context) -> BannerView {
        let b = BannerView(adSize: Self.size(width))
        b.adUnitID = Ads.bannerUnit
        b.rootViewController = UIApplication.shared.topViewController
        b.load(Request())
        return b
    }
    func updateUIView(_ v: BannerView, context: Context) {}
}
