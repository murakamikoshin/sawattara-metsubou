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

/// アプリが裏に回っていた1回ぶんの記録。
public struct Away: Codable, Equatable, Sendable {
    public enum Evidence: String, Codable, Sendable {
        /// まだ分からない(観測の途中でアプリが止められた場合もここに残る)
        case unknown
        /// 端末がロックされた
        case locked
        /// 観測できる時間が切れるまで、ロックされなかった
        case leftSuspected
    }

    public var beganAt: Double
    public var evidence: Evidence
    /// 裏に回ってから、証拠がそろうまでの秒数
    public var evidenceDelay: Double?
    public var callSeen: Bool

    public init(beganAt: Double, evidence: Evidence = .unknown, evidenceDelay: Double? = nil, callSeen: Bool = false) {
        self.beganAt = beganAt
        self.evidence = evidence
        self.evidenceDelay = evidenceDelay
        self.callSeen = callSeen
    }

    /// 最初に決まった証拠を採用する。ロックだけは、あとから分かっても上書きする(迷ったらセーフ)。
    public mutating func note(_ e: Evidence, at mono: Double) {
        guard e != .unknown, evidence != .locked else { return }
        if evidence == .leftSuspected && e != .locked { return }
        evidence = e
        evidenceDelay = mono - beganAt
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
    public var hasPasscode: Bool
    public var away: Away?
    /// どの島のための集中か
    public var target: Target
    /// 始めたときにお守りを持っていたか。あとから買った分は効かない
    public var charmed: Bool

    public init(id: UUID = UUID(), minutes: Int, now: ClockReading, countdown: Double, date: Date, hasPasscode: Bool,
                target: Target = .solo(.south), charmed: Bool = false) {
        self.target = target
        self.charmed = charmed
        self.id = id
        self.minutes = max(1, minutes)
        self.armedMono = now.mono
        self.startMono = now.mono + countdown
        self.bootID = now.bootID
        self.startDate = date.addingTimeInterval(countdown)
        self.hasPasscode = hasPasscode
    }

    public var duration: Double { Double(minutes) * 60 }
    public func elapsed(at mono: Double) -> Double { mono - startMono }
    public func remaining(at mono: Double) -> Double { max(0, duration - elapsed(at: mono)) }
}

public enum DoomCause: String, Codable, Sendable, CaseIterable {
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
    /// 時間が過ぎてから戻り、「離脱の疑い」が残っていたときに滅亡にするか。
    /// 実機テストで誤判定が0件と分かるまでは false(完走にする)。
    public var doomsSuspectedLeaveAfterEnd: Bool

    public init(doomsSuspectedLeaveAfterEnd: Bool = false) {
        self.doomsSuspectedLeaveAfterEnd = doomsSuspectedLeaveAfterEnd
    }

    public func judge(_ s: FocusSession, _ event: SessionEvent, now: ClockReading) -> Verdict {
        if rebooted(s, now) { return .void }
        let elapsed = s.elapsed(at: now.mono)
        // カウントダウンの間は、何をしても罰はない
        if elapsed < 0 { return event == .relaunched ? .void : .running }
        let over = elapsed >= s.duration

        switch event {
        case .tick:
            return over ? .completed : .running

        case .touch:
            return over ? .completed : .doomed(.touched)

        case .returned, .relaunched:
            if let away = s.away, away.callSeen {
                return over ? .completed : .running
            }
            if !over {
                if event == .relaunched { return .doomed(.relaunched) }
                // 裏に回った記録がないのに「戻った」と言われたら、触った証拠がないので続ける
                guard let away = s.away else { return .running }
                return .doomed(away.evidence == .locked ? .unlocked : .leftApp)
            }
            guard let away = s.away, away.evidence == .leftSuspected else { return .completed }
            // 時間が過ぎてから裏に回ったのなら、もう守りきっている
            if away.beganAt >= s.startMono + s.duration { return .completed }
            // パスコードがない端末は画面をつけっぱなしにしているので、裏に回ること自体が離脱
            if !s.hasPasscode { return .doomed(.leftApp) }
            return doomsSuspectedLeaveAfterEnd ? .doomed(.leftApp) : .completed
        }
    }

    func rebooted(_ s: FocusSession, _ now: ClockReading) -> Bool {
        if let a = s.bootID, let b = now.bootID, a != b { return true }
        // 起動の目印が取れなくても、時計が開始より前に戻っていれば再起動している
        return now.mono < s.armedMono
    }
}
