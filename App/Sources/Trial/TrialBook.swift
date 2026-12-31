import Foundation
import MetsubouCore
import Observation

/// 仕様書「段階1の実機テスト」の項目。いま試している項目を選んでおくと、結果が自動で数えられる。
enum TrialKind: String, CaseIterable, Codable, Identifiable {
    case autoLock, powerButton, unlockEarly, otherApp, callAnswer, callIgnore, notice, reboot, long

    var id: String { rawValue }

    var title: String {
        switch self {
        case .autoLock: "自動ロックで放置"
        case .powerButton: "電源ボタンでロック"
        case .unlockEarly: "ロック解除して時間前に戻る"
        case .otherApp: "他のアプリへ移って時間後に戻る"
        case .callAnswer: "着信に出る"
        case .callIgnore: "着信に出ない"
        case .notice: "ロック中に通知を受ける"
        case .reboot: "途中で再起動する"
        case .long: "180分を守りきる"
        }
    }

    var goal: Int {
        switch self {
        case .autoLock, .powerButton: 30
        case .unlockEarly, .otherApp: 20
        case .callAnswer, .callIgnore: 5
        case .notice: 10
        case .reboot: 3
        case .long: 2
        }
    }

    var expected: String {
        switch self {
        case .unlockEarly: "滅亡"
        case .otherApp: "離脱の疑い"
        case .reboot: "無効"
        default: "完走"
        }
    }

    func passed(_ r: SessionController.Result) -> Bool {
        switch self {
        case .unlockEarly:
            if case .doomed = r.verdict { return true }
            return false
        case .otherApp:
            return r.session.away?.evidence == .leftSuspected
        case .reboot:
            return r.verdict == .void
        case .autoLock, .powerButton, .notice, .long:
            // 完走していても「離脱の疑い」が付いたら、判定を厳しくしたときに誤って滅亡になる
            return r.verdict == .completed && r.session.away?.evidence != .leftSuspected
        case .callAnswer, .callIgnore:
            return r.verdict == .completed
        }
    }
}

@MainActor
@Observable
final class TrialBook {
    struct Score: Codable { var ok = 0; var ng = 0 }

    var kind: TrialKind = .autoLock { didSet { UserDefaults.standard.set(kind.rawValue, forKey: "trial.kind") } }
    private(set) var scores: [String: Score] = [:]

    init() {
        if let k = UserDefaults.standard.string(forKey: "trial.kind").flatMap(TrialKind.init) { kind = k }
        if let d = UserDefaults.standard.data(forKey: "trial.scores"),
           let s = try? JSONDecoder().decode([String: Score].self, from: d) { scores = s }
    }

    func score(_ k: TrialKind) -> Score { scores[k.rawValue] ?? Score() }

    func record(_ r: SessionController.Result) {
        var s = score(kind)
        let ok = kind.passed(r)
        if ok { s.ok += 1 } else { s.ng += 1 }
        scores[kind.rawValue] = s
        save()
        JudgeLog.shared.add("集計 \(kind.title) \(ok ? "合格" : "不合格")")
    }

    func undoLast(ok: Bool) {
        var s = score(kind)
        if ok { s.ok = max(0, s.ok - 1) } else { s.ng = max(0, s.ng - 1) }
        scores[kind.rawValue] = s
        save()
        JudgeLog.shared.add("集計 \(kind.title) 直前の1回を取り消し")
    }

    func reset() {
        scores = [:]
        save()
    }

    var report: String {
        TrialKind.allCases.map { k in
            let s = score(k)
            return "\(k.title): 合格\(s.ok) 不合格\(s.ng) / 目標\(k.goal)"
        }.joined(separator: "\n")
    }

    private func save() { UserDefaults.standard.set(try? JSONEncoder().encode(scores), forKey: "trial.scores") }
}
