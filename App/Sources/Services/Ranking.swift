import GameKit
import MetsubouCore
import UIKit

/// 全国番付。Game Center の週替わりの番付を2つ使う。落ちてもタイマーには影響しない。
@MainActor
final class Ranking {
    enum Board: String {
        case alive = "metsubou.alive"
        case lost = "metsubou.lost"
    }
    /// 最初の週が始まる時刻(1月4日 月曜 0時 日本時間)。それまでは Game Center が点数を受け取らない
    static let opens = Date(timeIntervalSince1970: 1_798_988_400)

    struct Row { var rank: Int; var name: Int; var gold: Bool; var minutes: Int; var me: Bool }
    enum Page {
        case ok(rows: [Row], me: Row?)
        case signedOut, failed
    }

    var onSignIn: (() -> Void)?
    private var pending: UIViewController?
    private var asked = false

    /// 起動時に呼ぶ。サインインの画面が要るときは、番付を開くまで出さない。
    func start() {
        guard !asked else { return }
        asked = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] vc, _ in
            // どのスレッドから呼ばれても落ちないように、メインに移してから触る
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.pending = vc
                    if GKLocalPlayer.local.isAuthenticated { self?.onSignIn?() }
                }
            }
        }
        GKAccessPoint.shared.isActive = false
    }

    func submit(_ minutes: Int, to board: Board, context: Int) async {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        try? await GKLeaderboard.submitScore(minutes, context: context, player: GKLocalPlayer.local, leaderboardIDs: [board.rawValue])
    }

    func load(_ board: Board, myName: Int, gold: Bool) async -> Page {
        if !GKLocalPlayer.local.isAuthenticated, let vc = pending, let top = UIApplication.shared.topViewController {
            pending = nil
            top.present(vc, animated: true)
        }
        guard GKLocalPlayer.local.isAuthenticated else { return .signedOut }
        do {
            guard let b = try await GKLeaderboard.loadLeaderboards(IDs: [board.rawValue]).first else { return .failed }
            let (mine, entries, _) = try await b.loadEntries(for: .global, timeScope: .allTime, range: NSRange(location: 1, length: 30))
            let me = GKLocalPlayer.local.gamePlayerID
            func row(_ e: GKLeaderboard.Entry) -> Row? {
                let isMe = e.player.gamePlayerID == me
                guard e.score > 0, let n = isMe ? (name: myName, gold: gold) : Shikona.decode(e.context) else { return nil }
                return Row(rank: e.rank, name: n.name, gold: n.gold, minutes: e.score, me: isMe)
            }
            return .ok(rows: entries.compactMap(row), me: mine.flatMap(row))
        } catch {
            return .failed
        }
    }
}

extension UIApplication {
    var activeScene: UIWindowScene? {
        let s = connectedScenes.compactMap { $0 as? UIWindowScene }
        return s.first { $0.activationState == .foregroundActive } ?? s.first
    }
    var topViewController: UIViewController? {
        var vc = activeScene?.windows.first(where: \.isKeyWindow)?.rootViewController
        while let p = vc?.presentedViewController { vc = p }
        return vc
    }
}
