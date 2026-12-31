import Foundation

/// 完走の画面を離れるときに、全画面広告を出してよいか。通算4回目の完走から2回に1回、1日3回まで。
public struct AdPolicy: Codable, Equatable, Sendable {
    public struct Config: Codable, Equatable, Sendable {
        public var enabled = true
        public var firstCompletion = 4
        public var every = 2
        public var perDay = 3
        public init() {}
    }
    public var shownToday = 0
    public var day = 0
    public init() {}

    public func bannerAllowed(completions: Int, noAds: Bool, config: Config) -> Bool {
        config.enabled && !noAds && completions >= config.firstCompletion
    }

    public func interstitialDue(completions: Int, noAds: Bool, watchedReward: Bool, finishedIsland: Bool, today: Day, config: Config) -> Bool {
        guard config.enabled, !noAds, !watchedReward, !finishedIsland, completions >= config.firstCompletion else { return false }
        guard (completions - config.firstCompletion) % max(1, config.every) == 0 else { return false }
        return (day == today.value ? shownToday : 0) < config.perDay
    }

    public mutating func didShow(today: Day) {
        if day != today.value { day = today.value; shownToday = 0 }
        shownToday += 1
    }
}
