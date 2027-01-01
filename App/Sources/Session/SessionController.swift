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
    private static let noticeID = "session-end"

    private(set) var session: FocusSession?
    private(set) var result: Result?
    /// 残り秒数。カウントダウン中は countdown に入る
    private(set) var remaining = 0.0
    private(set) var countdown = 0.0

    /// 結果が出たときに1回だけ呼ぶ
    @ObservationIgnored var onResult: ((Result) -> Void)?
    /// 前に戻ったが集中は続いているとき(通話のあとなど)
    @ObservationIgnored var onResume: (() -> Void)?
    /// 裏にいる間に、離脱したと決まったとき
    @ObservationIgnored var onLeft: ((FocusSession) -> Void)?
    @ObservationIgnored private var point: CGPoint?
    @ObservationIgnored private let store = SessionStore()
    @ObservationIgnored private let judge = SessionJudge()
    @ObservationIgnored private let monitor = LockMonitor()
    @ObservationIgnored private let log = JudgeLog.shared
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var inBackground = false

    init() {
        monitor.onSignal = { [weak self] in self?.handle($0) }
        let nc = NotificationCenter.default
        let watch: [(Notification.Name, @MainActor (SessionController) -> Void)] = [
            (UIApplication.willResignActiveNotification, { $0.note(ifRunning: "inactive になった") }),
            (UIApplication.didEnterBackgroundNotification, { $0.wentToBackground() }),
            (UIApplication.didBecomeActiveNotification, { $0.becameActive() }),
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
        let s = FocusSession(minutes: minutes, now: DeviceClock.now, countdown: Self.countdownSeconds,
                             date: Date(), hasPasscode: DeviceClock.hasPasscode, locksAtOnce: DeviceClock.locksAtOnce, target: target, charmed: charmed)
        session = s
        store.save(s)
        // パスコードがない端末はロックを見分けられないので、画面をつけたままにする
        UIApplication.shared.isIdleTimerDisabled = !s.hasPasscode
        scheduleNotice(for: s)
        log.add("開始 \(s.minutes)分 パスコード\(s.hasPasscode ? "あり" : "なし") 即ロック\(s.locksAtOnce == true ? "あり" : "なし") 起動ID\(s.bootID == nil ? "なし" : "あり") \(UIDevice.current.systemVersion) 低電力\(ProcessInfo.processInfo.isLowPowerModeEnabled ? "入" : "切")")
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

    private func wentToBackground() {
        inBackground = true
        guard var s = session else { return }
        s.away = Away(beganAt: DeviceClock.mono)
        session = s
        store.save(s)
        log.add("裏に回った 経過\(fmt(s.elapsed(at: DeviceClock.mono))) 明るさ\(String(format: "%.2f", UIScreen.main.brightness)) 猶予\(fmt(min(UIApplication.shared.backgroundTimeRemaining, 999)))")
        ticker?.cancel()
        monitor.beginWatching()
    }

    private func handle(_ signal: LockMonitor.Signal) {
        guard var s = session else { return }
        let now = DeviceClock.mono
        switch signal {
        case .call:
            log.add("通話の動き")
            guard s.away != nil else { return }
            s.noteCall()
        case .locked(let how):
            guard s.away != nil else { return }
            s.note(.locked, at: now)
            log.add("ロックを確認(\(how)) 裏に回って\(fmt(s.away?.evidenceDelay ?? 0))")
        case .leftSuspected:
            guard s.away != nil else { return }
            s.note(.leftSuspected, at: now)
            log.add("離脱の疑い 裏に回って\(fmt(s.away?.evidenceDelay ?? 0))")
        case .used:
            guard s.away != nil else { return }
            s.note(.usedAfterUnlock, at: now)
            log.add("ロックが外れたまま使われている 裏に回って\(fmt(s.away?.evidenceDelay ?? 0))")
        }
        let leftNow = s.leftForSure && session?.leftForSure == false
        session = s
        store.save(s)
        if leftNow {
            // 「終わりました」の代わりに、滅亡をその場で知らせる。結果の画面は、次に開いたときに出す
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.noticeID])
            onLeft?(s)
        }
    }

    private func becameActive() {
        let was = inBackground
        inBackground = false
        monitor.endWatching()
        guard session != nil else { return }
        if was {
            if monitor.callActive { session?.noteCall() }
            log.add("前に戻った")
            decide(.returned)
            if session != nil {
                session?.away = nil
                if let s = session { store.save(s) }
                runTicker()
                onResume?()
            }
        } else {
            log.add("active に戻った(裏には回っていない)")
        }
    }

    private func resumeAfterLaunch() {
        guard let s = store.load() else { return }
        session = s
        log.add("アプリを開き直した 証拠=\(s.away?.evidence.rawValue ?? "なし")")
        decide(.relaunched)
    }

    // MARK: 判定

    private func decide(_ e: SessionEvent) {
        guard let s = session else { return }
        let now = DeviceClock.now
        let v = judge.judge(s, e, now: now)
        guard v != .running else { return }
        log.add("結果 \(label(v)) きっかけ=\(e) 経過\(fmt(s.elapsed(at: now.mono)))/\(fmt(s.duration)) 証拠=\(s.away?.evidence.rawValue ?? "なし") 通話=\(s.away?.callSeen == true)")
        result = Result(verdict: v, session: s, elapsed: min(max(0, s.elapsed(at: now.mono)), s.duration),
                        point: point, live: e == .tick || e == .touch)
        cleanUp()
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
        monitor.endWatching()
        session = nil
        store.clear()
        UIApplication.shared.isIdleTimerDisabled = false
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.noticeID])
    }

    private func scheduleNotice(for s: FocusSession) {
        let c = UNMutableNotificationContent()
        c.title = "\(s.minutes)分、終わりました"
        c.body = "もうスマホを触って大丈夫です。"
        c.sound = .default
        let t = UNTimeIntervalNotificationTrigger(timeInterval: s.duration + Self.countdownSeconds, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.noticeID, content: c, trigger: t))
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
