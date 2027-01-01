import Foundation
import MetsubouCore

/// 端末に残すもの。1つのファイルにまとめ、ロック中でも書ける保護にする。
struct Saved: Codable {
    var game = GameState()
    var fx = "boom"
    var off: [String: Bool] = [:]
    var amb = "none"
    var name = Int.random(in: 0..<Shikona.count)
    var sound = true, haptics = true, join = true, notifyStreak = true, notifyWeekly = true
    var seenTitle = false, seenRules = false, reviewAsked = false
    var lastMinutes = 25
    var ads = AdPolicy()
    var breakUntil: Date?
    var onShared = false
    /// 生存中の番付を最後に送った週
    var rankWeek = 0
    var shared: SharedIsland?
    var seenEpoch = 0
    var sharedNote: String?
    /// 圏外で終わった回。つながったときに送る
    var outbox: [Outgoing] = []
    var flag = false
    /// 番付で見えなくした名前
    var hidden: [Int]?

    struct Outgoing: Codable, Equatable {
        var code: String
        var minutes: Int
        var day: Int
        /// nil なら完走
        var cause: String?
    }

    private static let url: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("saved.json")
    }()

    static func load() -> Saved {
        guard let d = try? Data(contentsOf: url) else { return Saved() }
        return (try? JSONDecoder().decode(Saved.self, from: d)) ?? Saved()
    }
    func write() {
        guard let d = try? JSONEncoder().encode(self) else { return }
        try? d.write(to: Self.url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
