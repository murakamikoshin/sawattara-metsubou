import CallKit
import UIKit

/// 裏に回ったあと、端末がロックされたのか、ほかのアプリへ移ったのかを観測する。判断はしない。
@MainActor
final class LockMonitor: NSObject, CXCallObserverDelegate {
    enum Signal: Equatable {
        case locked(String)
        case leftSuspected
        /// ロックのあと、外れたまま1分たった
        case used
        case call
    }

    var onSignal: ((Signal) -> Void)?

    private let calls = CXCallObserver()
    private var task: UIBackgroundTaskIdentifier = .invalid
    private var poll: Task<Void, Never>?
    private var locked = false
    private var willLock: NSObjectProtocol?

    override init() {
        super.init()
        calls.setDelegate(self, queue: .main)
        willLock = NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataWillBecomeUnavailableNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.sawLock("保護の予告") }
        }
    }

    var callActive: Bool { calls.calls.contains { !$0.hasEnded } }

    /// 裏に回った直後に呼ぶ。猶予が切れるまで1秒ごとに見る。
    func beginWatching() {
        endWatching()
        locked = false
        if callActive { onSignal?(.call) }
        task = UIApplication.shared.beginBackgroundTask(withName: "lock-watch") { [weak self] in
            // 猶予切れの合図はメインスレッドで来る。ここで終わらせないとアプリごと止められる
            MainActor.assumeIsolated { self?.expired() }
        }
        poll = Task { [weak self] in
            // 集中の音を流していると猶予が切れないので、45秒で打ち切る(ロックの反映は遅くても40秒ほど)
            let began = DeviceClock.mono
            while !Task.isCancelled {
                guard let self, !self.locked else { break }
                if !UIApplication.shared.isProtectedDataAvailable {
                    self.sawLock("データ保護")
                    break
                }
                // 通知を出す時間を残して、猶予が切れる少し前に決める
                if UIApplication.shared.backgroundTimeRemaining < 4 || DeviceClock.mono - began > 45 {
                    self.onSignal?(.leftSuspected)
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    if !Task.isCancelled { self.endTask() }
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            await self?.watchAfterLock()
        }
    }

    func endWatching() {
        poll?.cancel()
        poll = nil
        endTask()
    }

    private func endTask() {
        guard task != .invalid else { return }
        UIApplication.shared.endBackgroundTask(task)
        task = .invalid
    }

    private func sawLock(_ how: String) {
        guard UIApplication.shared.applicationState == .background || task != .invalid, !locked else { return }
        locked = true
        onSignal?(.locked(how))
        endTask()
    }

    private func expired() {
        if !locked { onSignal?(.leftSuspected) }
        endWatching()
    }

    /// 集中の音を流している間は、裏でも動ける。ロックが外れたまま1分たったら、使っているとみなす。
    /// 通知をのぞいただけなら画面はすぐ消えて鍵がかかるので、1分は続かない
    private func watchAfterLock() async {
        var since: Double?, last = DeviceClock.mono
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if Task.isCancelled { return }
            let now = DeviceClock.mono, slept = now - last > 10 // 止められていた間のことは分からないので、数え直す
            last = now
            guard UIApplication.shared.applicationState == .background, UIApplication.shared.isProtectedDataAvailable, !slept else { since = nil; continue }
            if let s = since { if now - s >= 60 { onSignal?(.used); return } } else { since = now }
        }
    }

    nonisolated func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        MainActor.assumeIsolated { onSignal?(.call) }
    }
}
