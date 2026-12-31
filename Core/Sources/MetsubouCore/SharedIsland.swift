import Foundation

/// 共同の島。Firestore の1文書をそのまま写したもの。
public struct SharedIsland: Codable, Equatable, Sendable {
    public struct Member: Codable, Equatable, Sendable {
        public var name: Int
        public var minutes: Int
        /// minutes を数えている世代。滅亡で epoch が進むと、前の世代の分は0に見える
        public var epoch: Int
        public var day: Int
        public var today: Int
        public init(name: Int, minutes: Int = 0, epoch: Int = 0, day: Int = 0, today: Int = 0) {
            self.name = name
            self.minutes = minutes
            self.epoch = epoch
            self.day = day
            self.today = today
        }
    }
    public struct Doom: Codable, Equatable, Sendable {
        public var uid: String
        public var name: Int
        public var cause: String
        public var minutes: Int
        public var at: Date
        public init(uid: String, name: Int, cause: String, minutes: Int, at: Date) {
            self.uid = uid
            self.name = name
            self.cause = cause
            self.minutes = minutes
            self.at = at
        }
    }

    public static let goal = 1800
    public static let maxMembers = 5
    public static let sleepDays = 14

    public var code: String
    public var minutes: Int
    public var epoch: Int
    public var members: [String: Member]
    public var last: Doom?
    public var active: Date

    public init(code: String, minutes: Int = 0, epoch: Int = 0, members: [String: Member] = [:], last: Doom? = nil, active: Date) {
        self.code = code
        self.minutes = minutes
        self.epoch = epoch
        self.members = members
        self.last = last
        self.active = active
    }

    public func minutes(of uid: String) -> Int {
        guard let m = members[uid], m.epoch == epoch else { return 0 }
        return m.minutes
    }
    public func today(of uid: String, on d: Day) -> Int {
        guard let m = members[uid], m.day == d.value else { return 0 }
        return m.today
    }
    public func isAsleep(now: Date) -> Bool { now.timeIntervalSince(active) > Double(Self.sleepDays) * 86400 }

    /// 完走を足したあとの姿
    public func adding(_ n: Int, by uid: String, name: Int, on d: Day) -> SharedIsland {
        var s = self
        s.minutes = min(Self.goal, minutes + n)
        s.members[uid] = Member(name: name, minutes: minutes(of: uid) + n, epoch: epoch, day: d.value, today: today(of: uid, on: d) + n)
        return s
    }

    public static func isCode(_ s: String) -> Bool { s.count == 8 && s.allSatisfy { $0.isASCII && $0.isNumber } }
}
