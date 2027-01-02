import MetsubouCore
import UserNotifications

/// 端末だけで予約する通知。サーバーからは送らない。
@MainActor
enum Notices {
    private static var center: UNUserNotificationCenter { .current() }

    /// 連続が切れそうな夜(21時)に1回。今日もう集中していれば、あすの分にする
    static func planStreak(on: Bool, streak: Int, studiedToday: Bool, today: Day) {
        center.removePendingNotificationRequests(withIdentifiers: ["streak"])
        guard on, streak >= 2 else { return }
        let fire = (studiedToday ? today.adding(1) : today).date.addingTimeInterval(21 * 3600)
        guard fire > Date() else { return }
        add("streak", title: "\(streak)日連続が、今日で切れます", body: "1分だけでも集中すれば続きます。", at: fire)
    }

    static func planWeekly(on: Bool) {
        center.removePendingNotificationRequests(withIdentifiers: ["weekly"])
        guard on else { return }
        var c = DateComponents()
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")
        c.weekday = 7
        c.hour = 8
        add("weekly", title: "今週のランキングが始まりました", body: "先週の順位は消えました。いちばん上はまだ空いています。", trigger: UNCalendarNotificationTrigger(dateMatching: c, repeats: true))
    }

    static func planBreak(until: Date?) {
        center.removePendingNotificationRequests(withIdentifiers: ["break"])
        guard let until else { return }
        add("break", title: "休憩が終わりました", body: "次の時間を決めて、スマホを置きましょう。", at: until)
    }

    static func now(_ id: String, title: String, body: String) { add(id, title: title, body: body, trigger: nil) }

    static func clearAll() { center.removeAllPendingNotificationRequests() }

    private static func add(_ id: String, title: String, body: String, at: Date) {
        add(id, title: title, body: body, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, at.timeIntervalSinceNow), repeats: false))
    }
    private static func add(_ id: String, title: String, body: String, trigger: UNNotificationTrigger?) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = .default
        center.add(UNNotificationRequest(identifier: id, content: c, trigger: trigger))
    }
}

/// アプリが前にいるときの通知。終わりの合図だけ音を鳴らし、ほかは出さない(集中の途中に鳴らさないため)
final class NoticeSound: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NoticeSound()
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        n.request.identifier == "session-end" ? [.sound] : []
    }
}
