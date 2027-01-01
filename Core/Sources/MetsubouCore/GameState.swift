import Foundation

public enum World: String, Codable, CaseIterable, Sendable {
    case south, snow, sakura, candy, volcano, desert

    /// 完成までの分数
    public var goal: Int {
        switch self {
        case .south: 600
        case .snow: 1500
        case .sakura: 1200
        case .candy: 900
        case .volcano: 1800
        case .desert: 3000
        }
    }
    /// 有料の島の商品。無料の島は nil
    public var product: Product? {
        switch self {
        case .south, .snow: nil
        case .sakura: .islandSakura
        case .candy: .islandCandy
        case .volcano: .islandVolcano
        case .desert: .islandDesert
        }
    }
}

/// どの島を育てているか。共同の島は個人の島とも番付とも混ざらない。
public enum Target: Codable, Equatable, Sendable {
    case solo(World)
    case shared(code: String)
}

public enum Deco: String, Codable, CaseIterable, Sendable {
    case duck, parasol, snowman, moai, balloon, whale, ufo, rainbow
}

/// 日本時間の1日を yyyyMMdd の整数で表す。
public struct Day: Hashable, Comparable, Codable, Sendable {
    public var value: Int
    public init(_ v: Int) { value = v }

    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        c.firstWeekday = 2
        return c
    }()

    public init(date: Date) {
        let p = Self.calendar.dateComponents([.year, .month, .day], from: date)
        value = p.year! * 10000 + p.month! * 100 + p.day!
    }
    public var date: Date {
        Self.calendar.date(from: DateComponents(year: value / 10000, month: value / 100 % 100, day: value % 100))!
    }
    public func adding(_ n: Int) -> Day { Day(date: Self.calendar.date(byAdding: .day, value: n, to: date)!) }
    public static func < (a: Day, b: Day) -> Bool { a.value < b.value }

    /// その日を含む番付の週の初日。番付は土曜0時に切りかわる
    public var boardWeek: Day {
        let w = Self.calendar.component(.weekday, from: date) // 日=1
        return adding(-(w % 7))
    }
}

/// 1回の結果で、島と記録がどう変わったか。画面はこれを見て動く。
public struct Outcome: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case completed, doomed, guarded, void }
    public var kind: Kind
    public var minutes: Int
    public var before: Int
    public var after: Int
    /// この回で島が完成した
    public var finishedIsland = false
    /// 番付に送る「生存中」の分数(送らないときは nil)
    public var rankAlive: Int?
    /// 番付に送る「今週の滅亡」の分数
    public var rankLost: Int?

    public init(kind: Kind, minutes: Int, before: Int, after: Int, finishedIsland: Bool = false, rankAlive: Int? = nil, rankLost: Int? = nil) {
        self.kind = kind
        self.minutes = minutes
        self.before = before
        self.after = after
        self.finishedIsland = finishedIsland
        self.rankAlive = rankAlive
        self.rankLost = rankLost
    }
}

/// 端末に残すもの全部。滅亡で消えるのは progress の1つと alive だけ。
public struct GameState: Codable, Equatable, Sendable {
    public var progress: [String: Int] = [:]
    /// 島ごとの完成回数。完成した姿はいつでも見られる
    public var clears: [String: Int] = [:]
    public var current: World = .south
    /// 滅亡せずに続いている分数(番付の点数)
    public var alive = 0
    public var total = 0
    public var best = 0
    public var deaths = 0
    public var completions = 0
    public var days: [Int: Int] = [:]
    public var charm = 0
    public var decos: [Deco] = []
    /// 同じ回を二重に数えないための目印
    public var lastSettled: UUID?

    public static let charmLimit = 1
    /// 1日の合計がこれを超えた日は、番付に送らない
    public static let rankDayLimit = 20 * 60

    public init() {}

    public func minutes(of w: World) -> Int { progress[w.rawValue] ?? 0 }
    public func isFinished(_ w: World) -> Bool { clears[w.rawValue, default: 0] > 0 }
    /// 完成した姿のまま、次の周をまだ始めていない
    public func isResting(_ w: World) -> Bool { minutes(of: w) >= w.goal }

    /// 完成した島を、もう一度無人島から育てる。完成回数は残る
    public mutating func startOver(_ w: World) {
        if isResting(w) { progress[w.rawValue] = 0 }
    }

    public func canPlay(_ w: World, owned: Ownership) -> Bool {
        if let p = w.product { return owned.has(p) }
        return w == .south || isFinished(.south) || minutes(of: .snow) > 0
    }

    public func studied(on d: Day) -> Int { days[d.value] ?? 0 }
    public func studied(last n: Int, endingAt d: Day) -> Int { (0..<n).reduce(0) { $0 + studied(on: d.adding(-$1)) } }

    /// 連続日数。今日まだでも、きのうまで続いていれば切れていない
    public func streak(today: Day) -> Int {
        var d = studied(on: today) > 0 ? today : today.adding(-1), n = 0
        while studied(on: d) > 0 { n += 1; d = d.adding(-1) }
        return n
    }

    // MARK: 1回の結果

    public mutating func complete(id: UUID, minutes: Int, target: Target, on day: Day) -> Outcome? {
        guard lastSettled != id else { return nil }
        lastSettled = id
        total += minutes
        completions += 1
        days[day.value, default: 0] += minutes
        switch target {
        case .shared:
            return Outcome(kind: .completed, minutes: minutes, before: 0, after: 0)
        case .solo(let w):
            let before = self.minutes(of: w), after = min(w.goal, before + minutes)
            progress[w.rawValue] = after
            alive += minutes
            best = max(best, alive)
            var o = Outcome(kind: .completed, minutes: minutes, before: before, after: after)
            if after >= w.goal, before < w.goal {
                clears[w.rawValue, default: 0] += 1
                o.finishedIsland = true
            }
            if studied(on: day) <= Self.rankDayLimit { o.rankAlive = alive }
            return o
        }
    }

    /// charmed: 始めたときにお守りを持っていたか
    public mutating func doom(id: UUID, minutes: Int, target: Target, charmed: Bool) -> Outcome? {
        guard lastSettled != id else { return nil }
        lastSettled = id
        guard case .solo(let w) = target else {
            deaths += 1
            return Outcome(kind: .doomed, minutes: minutes, before: 0, after: 0)
        }
        let before = self.minutes(of: w)
        if charmed, charm > 0 {
            charm -= 1
            alive = 0
            return Outcome(kind: .guarded, minutes: minutes, before: before, after: before, rankAlive: 0)
        }
        // 完成した島は、もう滅びない。番付の時間だけを失う
        let after = isResting(w) ? before : 0
        let lost = alive
        progress[w.rawValue] = after
        alive = 0
        deaths += 1
        return Outcome(kind: .doomed, minutes: minutes, before: before, after: after, rankAlive: 0, rankLost: lost >= 60 ? lost : nil)
    }

    public mutating func nextDeco() -> Deco? {
        guard let d = Deco.allCases.first(where: { !decos.contains($0) }) else { return nil }
        decos.append(d)
        return d
    }
    public var hasDecoLeft: Bool { decos.count < Deco.allCases.count }
}
