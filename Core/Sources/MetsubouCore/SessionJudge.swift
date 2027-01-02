import Foundation

// 「触ったら滅亡」の判定。画面にもiOSの機能にも触れない。
// 出来事を渡すと、続行・完走・滅亡・無効のどれかを返す。迷ったらセーフに倒す。

/// ある瞬間の時計。mono は端末が眠っていても進み、時計の設定を変えてもずれない秒数。
public struct ClockReading: Codable, Equatable, Sendable {
    public var mono: Double
    /// 起動ごとに変わる目印。取れない端末では nil
    public var bootID: String?

    public init(mono: Double, bootID: String?) {
        self.mono = mono
        self.bootID = bootID
    }
}

/// 集中の途中でアプリから離れた記録。計っている間は画面をつけたままにするので、裏に回るのは、ほかのアプリへ移ったか、電源ボタンを押したときだけ。
public struct Left: Codable, Equatable, Sendable {
    public var at: Double
    /// 離れてから数秒たっても、端末が動いていた。電池切れや電源オフの途中で裏に回っただけなら false のまま
    public var sure = false
    public init(at: Double, sure: Bool = false) {
        self.at = at
        self.sure = sure
    }
}

public struct FocusSession: Codable, Equatable, Sendable {
    public var id: UUID
    public var minutes: Int
    /// カウントダウンが終わって、計り始める時刻(mono)
    public var startMono: Double
    public var bootID: String?
    /// ボタンを押した時刻(mono)。再起動の見分けに使う
    public var armedMono: Double
    /// 表示と集計用の日時。判定には使わない
    public var startDate: Date
    public var left: Left?
    /// 電話に出たので、そこまでの分で終わりにした。minutes は数えられる分に縮めてある(1分たっていなければ0)
    public var cutByCall: Bool?
    /// どの島のための集中か
    public var target: Target
    /// 始めたときにお守りを持っていたか。あとから買った分は効かない
    public var charmed: Bool

    public init(id: UUID = UUID(), minutes: Int, now: ClockReading, countdown: Double, date: Date,
                target: Target = .solo(.south), charmed: Bool = false) {
        self.target = target
        self.charmed = charmed
        self.id = id
        self.minutes = max(1, minutes)
        self.armedMono = now.mono
        self.startMono = now.mono + countdown
        self.bootID = now.bootID
        self.startDate = date.addingTimeInterval(countdown)
    }

    public var duration: Double { Double(minutes) * 60 }
    public func elapsed(at mono: Double) -> Double { mono - startMono }
    public func remaining(at mono: Double) -> Double { max(0, duration - elapsed(at: mono)) }

    public enum Leaving: Equatable, Sendable {
        /// まだ数えていない。罰なしで取り消す
        case cancelled
        /// 電話に出た。そこまでの分で終わり
        case cut
        case left
        /// もう時間が過ぎていた
        case fine
    }

    /// アプリが裏に回った
    public mutating func leave(at mono: Double, onCall: Bool) -> Leaving {
        let e = elapsed(at: mono)
        if e < 0 { return .cancelled }
        if e >= duration { return .fine }
        if onCall {
            minutes = Int(e / 60)
            cutByCall = true
            return .cut
        }
        left = Left(at: mono)
        return .left
    }
}

public enum DoomCause: String, Codable, Sendable, CaseIterable {
    /// unlocked は、ロックを許していた頃の共同の島の記録を読むためだけに残す
    case touched, leftApp, unlocked, relaunched
}

public enum Verdict: Equatable, Sendable {
    case running
    case completed
    case doomed(DoomCause)
    /// その回だけ無かったことにする。島はそのまま、時間も足さない
    case void
}

public enum SessionEvent: Equatable, Sendable {
    /// 何も起きていない。残り時間の確認だけ
    case tick
    /// タイマーの画面に触った
    case touch
    /// 裏に回っていたアプリが前に戻った
    case returned
    /// アプリが終了したあと、開き直された
    case relaunched
}

public struct SessionJudge: Sendable {
    public init() {}

    public func judge(_ s: FocusSession, _ event: SessionEvent, now: ClockReading) -> Verdict {
        // 離れたことが確かなら、あとから再起動しても取り消せない
        if s.left?.sure == true { return .doomed(.leftApp) }
        if s.cutByCall == true { return s.minutes > 0 ? .completed : .void }
        if rebooted(s, now) { return .void }
        let elapsed = s.elapsed(at: now.mono)
        // カウントダウンの間は、何をしても罰はない
        if elapsed < 0 { return event == .relaunched ? .void : .running }
        let over = elapsed >= s.duration

        switch event {
        case .tick: return over ? .completed : .running
        case .touch: return over ? .completed : .doomed(.touched)
        case .returned:
            // 時間が過ぎてから戻っても、途中で離れたことは変わらない
            if s.left != nil { return .doomed(.leftApp) }
            return over ? .completed : .running
        case .relaunched:
            if s.left != nil { return .doomed(.leftApp) }
            return over ? .completed : .doomed(.relaunched)
        }
    }

    func rebooted(_ s: FocusSession, _ now: ClockReading) -> Bool {
        if let a = s.bootID, let b = now.bootID, a != b { return true }
        // 起動の目印が取れなくても、時計が開始より前に戻っていれば再起動している
        return now.mono < s.armedMono
    }
}
