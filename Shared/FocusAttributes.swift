import ActivityKit
import Foundation

/// ロック画面に出す残り時間
struct FocusAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var start: Date
        var end: Date
    }
    var minutes: Int
    var island: String
}
