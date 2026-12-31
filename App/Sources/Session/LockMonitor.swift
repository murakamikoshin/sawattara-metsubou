import CallKit
import UIKit

/// 裏に回ったあと、端末がロックされたのか、ほかのアプリへ移ったのかを観測する。判断はしない。
@MainActor
final class LockMonitor: NSObject, CXCallObserverDelegate {
    enum Signal: Equatable {
        case locked(String)
        case leftSuspected
        case call
    }

    var onSignal: ((Signal) -> Void)?

    private let calls = CXCallObserver()
    private var task: UIBackgroundTaskIdentifier = .invalid
    private var poll: Task<Void, Never>?
    private var willLock: NSObjectProtocol?

    override init() {
        super.init()
        calls.setDelegate(self, queue: .main)
        willLock = NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataWillBecomeUnavailableNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.settle(.locked("保護の予告")) }
        }
    }

    var callActive: Bool { calls.calls.contains { !$0.hasEnded } }

    /// 裏に回った直後に呼ぶ。猶予が切れるまで1秒ごとに見る。
    func beginWatching() {
        endWatching()
        if callActive { onSignal?(.call) }
        task = UIApplication.shared.beginBackgroundTask(withName: "lock-watch") { [weak self] in
            // 猶予切れの合図はメインスレッドで来る。ここで終わらせないとアプリごと止められる
            MainActor.assumeIsolated { self?.settle(.leftSuspected) }
        }
        poll = Task { [weak self] in
            // 集中の音を流していると猶予が切れないので、45秒で打ち切る(ロックの反映は遅くても40秒ほど)
            let began = DeviceClock.mono
            while !Task.isCancelled {
                guard let self else { return }
                if !UIApplication.shared.isProtectedDataAvailable {
                    self.settle(.locked("データ保護"))
                    return
                }
                if UIApplication.shared.backgroundTimeRemaining < 2 || DeviceClock.mono - began > 45 {
                    self.settle(.leftSuspected)
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    func endWatching() {
        poll?.cancel()
        poll = nil
        if task != .invalid {
            UIApplication.shared.endBackgroundTask(task)
            task = .invalid
        }
    }

    private func settle(_ s: Signal) {
        guard UIApplication.shared.applicationState == .background || task != .invalid else { return }
        onSignal?(s)
        endWatching()
    }

    nonisolated func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        MainActor.assumeIsolated { onSignal?(.call) }
    }
}
