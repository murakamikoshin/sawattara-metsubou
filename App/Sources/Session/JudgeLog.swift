import Foundation

/// 判定の理由を時刻つきで残す。端末の中だけに置き、外へは本人が共有したときだけ出る。
final class JudgeLog {
    static let shared = JudgeLog()
    private let url: URL
    private let stamp: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP_POSIX")
        f.dateFormat = "MM/dd HH:mm:ss.S"
        return f
    }()

    private init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("judge.log")
    }

    func add(_ text: String) {
        let line = Data("\(stamp.string(from: Date()))  \(text)\n".utf8)
        if let h = try? FileHandle(forWritingTo: url) {
            defer { try? h.close() }
            _ = try? h.seekToEnd()
            try? h.write(contentsOf: line)
        } else {
            try? line.write(to: url, options: [.completeFileProtectionUntilFirstUserAuthentication])
        }
    }

    var text: String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }
    func clear() { try? FileManager.default.removeItem(at: url) }
}
