import CallKit
import MetsubouCore
import Observation
import UIKit
import UserNotifications

/// 1回の集中を、始めてから終わるまで受け持つ。画面はこれだけを見る。
@MainActor
@Observable
final class SessionController {
    struct Result: Equatable {
        var verdict: Verdict
        var session: FocusSession
        var elapsed: Double
        /// 触った場所(画面の座標)。触って終わったとき以外は nil
        var point: CGPoint?
        /// 画面を見ている間に終わったか。裏や終了中に決まっていたら false
        var live: Bool
    }

    static let countdownSeconds = 10.0
    static let noticeID = "session-end"

    private(set) var session: FocusSession?
    private(set) var result: Result?
    /// 残り秒数。カウントダウン中は countdown に入る
    private(set) var remaining = 0.0
    private(set) var countdown = 0.0

    /// 結果が出たときに1回だけ呼ぶ
    @ObservationIgnored var onResult: ((Result) -> Void)?
    /// 前に戻ったが集中は続いているとき
    @ObservationIgnored var onResume: (() -> Void)?
    /// 離れて数秒たち、滅亡が決まったとき。アプリは裏にいる
    @ObservationIgnored var onLeft: ((FocusSession) -> Void)?
    /// 数え始める前に離れたので、取り消した。アプリが前に戻ってから呼ぶ
    @ObservationIgnored var onCancelled: (() -> Void)?
    /// 伏せて画面が消えた、または戻った
    @ObservationIgnored var onDark: ((Bool) -> Void)?
    @ObservationIgnored private var point: CGPoint?
    @ObservationIgnored private let store = SessionStore()
    @ObservationIgnored private let judge = SessionJudge()
    @ObservationIgnored private let calls = CXCallObserver()
    @ObservationIgnored private var earlierCalls = Set<UUID>()
    @ObservationIgnored private var cancelled = false
    @ObservationIgnored private var confirm: Task<Void, Never>?
    @ObservationIgnored private var leave: UIBackgroundTaskIdentifier = .invalid
    @ObservationIgnored private let log = JudgeLog.shared
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var inBackground = false

    init() {
        let nc = NotificationCenter.default
        let watch: [(Notification.Name, @MainActor (SessionController) -> Void)] = [
            (UIApplication.willResignActiveNotification, { $0.note(ifRunning: "inactive になった") }),
            (UIApplication.didEnterBackgroundNotification, { $0.wentToBackground() }),
            (UIApplication.didBecomeActiveNotification, { $0.becameActive() }),
            (UIDevice.proximityStateDidChangeNotification, { $0.onDark?(UIDevice.current.proximityState) }),
        ]
        for (name, act) in watch {
            nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if let self { act(self) } }
            }
        }
        resumeAfterLaunch()
    }

    // MARK: 操作

    func start(minutes: Int, target: Target = .solo(.south), charmed: Bool = false) async {
        guard session == nil else { return }
        // 終わりの通知の許可は、計り始める前に聞く(途中で出ると触ることになる)
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
        guard session == nil else { return }

        result = nil
        let s = FocusSession(minutes: minutes, now: DeviceClock.now, countdown: Self.countdownSeconds, date: Date(), target: target, charmed: charmed)
        session = s
        store.save(s)
        earlierCalls = Set(calls.calls.filter { !$0.hasEnded }.map(\.uuid))
        keepScreen(true)
        log.add("開始 \(s.minutes)分 起動ID\(s.bootID == nil ? "なし" : "あり") \(UIDevice.current.systemVersion) 近接\(UIDevice.current.isProximityMonitoringEnabled ? "あり" : "なし") 低電力\(ProcessInfo.processInfo.isLowPowerModeEnabled ? "入" : "切")")
        runTicker()
    }

    /// カウントダウン中だけ効く
    func cancelCountdown() {
        guard let s = session, s.elapsed(at: DeviceClock.mono) < 0 else { return }
        log.add("カウントダウンで取り消し")
        cleanUp()
    }

    func touched(at p: CGPoint? = nil) {
        point = p
        decide(.touch)
        point = nil
    }

    func dismissResult() { result = nil }

    // MARK: 出来事

    /// 計っている間は画面をつけたままにし、伏せたら近接センサーで暗くする。
    /// アプリがずっと動いているので、裏に回ったら、それは離れたということになる
    private func keepScreen(_ on: Bool) {
        UIApplication.shared.isIdleTimerDisabled = on
        UIDevice.current.isProximityMonitoringEnabled = on
    }

    /// 始めたあとにかかってきた電話に出ているか。通話しながら始めて離れるのは、電話のせいにできない
    private var onCall: Bool { calls.calls.contains { !$0.hasEnded && !earlierCalls.contains($0.uuid) } }

    private func wentToBackground() {
        inBackground = true
        guard var s = session else { return }
        ticker?.cancel()
        let how = s.leave(at: DeviceClock.mono, onCall: onCall)
        log.add("裏に回った \(how) 経過\(fmt(s.elapsed(at: DeviceClock.mono)))")
        if how == .cancelled {
            cancelled = true
            cleanUp()
            return
        }
        session = s
        store.save(s)
        guard how == .left else { return }
        // 電池切れや電源オフの途中でも裏に回る。数秒たっても動いていれば、離れたと決めて知らせる
        leave = UIApplication.shared.beginBackgroundTask(withName: "left") { [weak self] in
            MainActor.assumeIsolated { self?.endLeave() }
        }
        confirm = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, let self, var s = self.session, s.left != nil else { return }
            s.left?.sure = true
            self.session = s
            self.store.save(s)
            self.log.add("離れたと決めた")
            self.onLeft?(s)
            try? await Task.sleep(nanoseconds: 1_500_000_000) // 通知を出し終えるまで
            if !Task.isCancelled { self.endLeave() }
        }
    }

    private func endLeave() {
        confirm?.cancel()
        confirm = nil
        guard leave != .invalid else { return }
        UIApplication.shared.endBackgroundTask(leave)
        leave = .invalid
    }

    private func becameActive() {
        let was = inBackground
        inBackground = false
        endLeave()
        if cancelled {
            cancelled = false
            onCancelled?()
        }
        guard session != nil else { return }
        log.add(was ? "前に戻った" : "active に戻った(裏には回っていない)")
        guard was else { return }
        decide(.returned)
        if session != nil {
            runTicker()
            onResume?()
        }
    }

    private func resumeAfterLaunch() {
        guard let s = store.load() else { return }
        session = s
        log.add("アプリを開き直した 離脱=\(s.left != nil)")
        decide(.relaunched)
        // 数えている途中で開き直せるのは、再起動を見分けられない端末だけ
    }

    // MARK: 判定

    private func decide(_ e: SessionEvent) {
        guard let s = session else { return }
        let now = DeviceClock.now
        let v = judge.judge(s, e, now: now)
        guard v != .running else { return }
        log.add("結果 \(label(v)) きっかけ=\(e) 経過\(fmt(s.elapsed(at: now.mono)))/\(fmt(s.duration)) 離脱=\(s.left != nil) 電話=\(s.cutByCall == true)")
        result = Result(verdict: v, session: s, elapsed: min(max(0, s.elapsed(at: now.mono)), s.duration),
                        point: point, live: e == .tick || e == .touch)
        cleanUp()
        if v == .completed, e == .tick { ring(s) }
        if let r = result { onResult?(r) }
    }

    private func runTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, let s = self.session else { return }
                let now = DeviceClock.mono
                self.countdown = max(0, -s.elapsed(at: now))
                self.remaining = min(s.duration, s.remaining(at: now))
                self.decide(.tick)
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
        }
    }

    private func cleanUp() {
        ticker?.cancel()
        endLeave()
        session = nil
        store.clear()
        keepScreen(false)
    }

    /// 時間が来たことを、通知の音で知らせる。アプリが前にいるので、音だけ鳴って表示は出ない(NoticeSound)
    private func ring(_ s: FocusSession) {
        let c = UNMutableNotificationContent()
        c.title = "\(s.minutes)分、終わりました"
        c.body = "もうスマホを触って大丈夫です。"
        c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.noticeID, content: c, trigger: nil))
    }

    private func note(ifRunning t: String) { if session != nil { log.add(t) } }
    private func fmt(_ s: Double) -> String { String(format: "%.1f秒", s) }

    private func label(_ v: Verdict) -> String {
        switch v {
        case .running: "続行"
        case .completed: "完走"
        case .doomed(let c): "滅亡(\(c.rawValue))"
        case .void: "無効"
        }
    }
}
