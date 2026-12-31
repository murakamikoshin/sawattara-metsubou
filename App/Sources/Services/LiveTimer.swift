import ActivityKit
import Foundation

/// ロック画面の残り時間(Live Activity)。出せない端末や設定では何もしない。
@MainActor
enum LiveTimer {
    static func start(minutes: Int, island: String, from: Date) {
        endAll()
        // Live Activity は最長8時間。それより長い集中では途中で消えるので出さない
        guard ActivityAuthorizationInfo().areActivitiesEnabled, minutes <= 8 * 60 else { return }
        let end = from.addingTimeInterval(Double(minutes) * 60)
        let content = ActivityContent(state: FocusAttributes.ContentState(start: from, end: end), staleDate: end)
        _ = try? Activity.request(attributes: FocusAttributes(minutes: minutes, island: island), content: content)
    }

    static func endAll() {
        for a in Activity<FocusAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
