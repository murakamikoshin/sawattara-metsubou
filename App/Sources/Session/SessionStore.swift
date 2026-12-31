import Foundation
import MetsubouCore

/// 進行中の1回をファイルに置く。ロック中も書けるように、保護は「最初の解除まで」にする。
struct SessionStore {
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("session.json")
    }

    func load() -> FocusSession? {
        guard let d = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(FocusSession.self, from: d)
    }

    func save(_ s: FocusSession) {
        guard let d = try? JSONEncoder().encode(s) else { return }
        try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func clear() { try? FileManager.default.removeItem(at: url) }
}
