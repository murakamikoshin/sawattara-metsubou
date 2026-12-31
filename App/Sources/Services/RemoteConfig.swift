import Foundation
import MetsubouCore

/// サイトに置いた小さな設定ファイル。読めないときは、前に読めた値か内蔵の値で動く。
struct RemoteConfig: Codable {
    var ads = AdPolicy.Config()
    var charmSale = true

    static let url = URL(string: "https://koshinstudio.com/metsubou/config.json")!
    private static let key = "remote.config"

    static var saved: RemoteConfig {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(RemoteConfig.self, from: $0) } ?? RemoteConfig()
    }

    static func fetch() async -> RemoteConfig? {
        var r = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        r.httpMethod = "GET"
        guard let (d, res) = try? await URLSession.shared.data(for: r), (res as? HTTPURLResponse)?.statusCode == 200,
              let c = try? JSONDecoder().decode(RemoteConfig.self, from: d) else { return nil }
        UserDefaults.standard.set(d, forKey: key)
        return c
    }
}
