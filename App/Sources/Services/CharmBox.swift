import Foundation
import Security

/// お守りの個数と応援ポイント。アプリを消して入れ直しても残るように、キーチェーンに置く。
enum CharmBox: String {
    case charm, cheer

    private var base: [String: Any] { [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.koshin.metsubou.\(rawValue)",
        kSecAttrAccount as String: "count",
    ] }

    var count: Int {
        var q = base
        q[kSecReturnData as String] = true
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return 0 }
        return Int(String(decoding: d, as: UTF8.self)) ?? 0
    }

    func set(_ n: Int) {
        let v: [String: Any] = [kSecValueData as String: Data(String(max(0, n)).utf8),
                                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        if SecItemUpdate(base as CFDictionary, v as CFDictionary) == errSecItemNotFound {
            SecItemAdd(base.merging(v) { $1 } as CFDictionary, nil)
        }
    }
}
