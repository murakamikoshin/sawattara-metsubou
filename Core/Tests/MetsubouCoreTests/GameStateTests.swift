import XCTest
@testable import MetsubouCore

final class GameStateTests: XCTestCase {
    let d = Day(20261231)

    func testDays() {
        XCTAssertEqual(d.adding(1), Day(20270101))
        XCTAssertEqual(d.boardWeek, Day(20261226)) // 2026-12-31 は木曜
        XCTAssertEqual(Day(20270102).boardWeek, Day(20270102))
        XCTAssertEqual(Day(20270103).boardWeek, Day(20270102)) // 日曜は前の日の土曜から
        XCTAssertEqual(Day(20270101).boardWeek, Day(20261226))
        XCTAssertEqual(Day(date: Date(timeIntervalSince1970: 1_798_729_200)), Day(20270101)) // 日本の0時で変わる
        XCTAssertEqual(Day(date: Date(timeIntervalSince1970: 1_798_729_199)), d)
    }

    func testCompleteGrows() {
        var g = GameState()
        let o = g.complete(id: UUID(), minutes: 25, target: .solo(.south), on: d)!
        XCTAssertEqual([o.before, o.after, o.rankAlive], [0, 25, 25])
        XCTAssertEqual([g.total, g.alive, g.best, g.completions, g.studied(on: d)], [25, 25, 25, 1, 25])
    }

    func testDoomLosesOnlyThisIsland() {
        var g = GameState()
        _ = g.complete(id: UUID(), minutes: 600, target: .solo(.south), on: d)
        _ = g.complete(id: UUID(), minutes: 90, target: .solo(.snow), on: d)
        let o = g.doom(id: UUID(), minutes: 25, target: .solo(.snow), charmed: false)!
        XCTAssertEqual(o.kind, .doomed)
        XCTAssertEqual([o.before, o.after, o.rankAlive, o.rankLost], [90, 0, 0, 690])
        XCTAssertEqual(g.minutes(of: .snow), 0)
        XCTAssertEqual(g.minutes(of: .south), 600)
        XCTAssertTrue(g.isFinished(.south))
        XCTAssertEqual([g.total, g.best, g.studied(on: d), g.alive, g.deaths], [690, 690, 690, 0, 1])
    }

    func testFinishedIslandNeverDies() {
        var g = GameState()
        let o = g.complete(id: UUID(), minutes: 700, target: .solo(.south), on: d)!
        XCTAssertTrue(o.finishedIsland)
        XCTAssertEqual(o.after, 600)
        let again = g.complete(id: UUID(), minutes: 10, target: .solo(.south), on: d)!
        XCTAssertFalse(again.finishedIsland)
        _ = g.doom(id: UUID(), minutes: 5, target: .solo(.south), charmed: false)
        XCTAssertEqual(g.minutes(of: .south), 600)
    }

    func testSecondRound() {
        var g = GameState()
        _ = g.complete(id: UUID(), minutes: 30, target: .solo(.south), on: d)
        g.startOver(.south)
        XCTAssertEqual(g.minutes(of: .south), 30, "育てている途中では効かない")
        _ = g.complete(id: UUID(), minutes: 600, target: .solo(.south), on: d)
        g.startOver(.south)
        XCTAssertEqual(g.minutes(of: .south), 0)
        XCTAssertTrue(g.isFinished(.south))
        _ = g.complete(id: UUID(), minutes: 60, target: .solo(.south), on: d)
        _ = g.doom(id: UUID(), minutes: 5, target: .solo(.south), charmed: false)
        XCTAssertEqual(g.minutes(of: .south), 0, "2周目は滅びる")
        XCTAssertTrue(g.complete(id: UUID(), minutes: 600, target: .solo(.south), on: d)!.finishedIsland)
        XCTAssertEqual(g.clears["south"], 2)
    }

    func testShortLossIsNotRanked() {
        var g = GameState()
        _ = g.complete(id: UUID(), minutes: 59, target: .solo(.south), on: d)
        XCTAssertNil(g.doom(id: UUID(), minutes: 5, target: .solo(.south), charmed: false)!.rankLost)
    }

    func testCharm() {
        var g = GameState()
        _ = g.complete(id: UUID(), minutes: 120, target: .solo(.south), on: d)
        g.charm = 1
        let o = g.doom(id: UUID(), minutes: 25, target: .solo(.south), charmed: true)!
        XCTAssertEqual(o.kind, .guarded)
        XCTAssertEqual([g.minutes(of: .south), g.alive, g.charm, g.deaths], [120, 0, 0, 0])
        XCTAssertEqual(o.rankAlive, 0)
        g.charm = 1 // 始めたあとに買ったお守りは効かない
        XCTAssertEqual(g.doom(id: UUID(), minutes: 5, target: .solo(.south), charmed: false)!.kind, .doomed)
        XCTAssertEqual(g.charm, 1)
    }

    func testSharedIslandTouchesNothingPersonal() {
        var g = GameState()
        _ = g.complete(id: UUID(), minutes: 60, target: .solo(.south), on: d)
        g.charm = 1
        let c = g.complete(id: UUID(), minutes: 30, target: .shared(code: "うみ4827"), on: d)!
        XCTAssertNil(c.rankAlive)
        let o = g.doom(id: UUID(), minutes: 30, target: .shared(code: "うみ4827"), charmed: true)!
        XCTAssertEqual(o.kind, .doomed)
        XCTAssertEqual([g.minutes(of: .south), g.alive, g.charm, g.total], [60, 60, 1, 90])
    }

    func testSameSessionCountsOnce() {
        var g = GameState()
        let id = UUID()
        XCTAssertNotNil(g.complete(id: id, minutes: 25, target: .solo(.south), on: d))
        XCTAssertNil(g.complete(id: id, minutes: 25, target: .solo(.south), on: d))
        XCTAssertNil(g.doom(id: id, minutes: 25, target: .solo(.south), charmed: false))
        XCTAssertEqual(g.total, 25)
    }

    func testRankingStopsOver20Hours() {
        var g = GameState()
        XCTAssertNotNil(g.complete(id: UUID(), minutes: 1200, target: .solo(.south), on: d)!.rankAlive)
        XCTAssertNil(g.complete(id: UUID(), minutes: 1, target: .solo(.south), on: d)!.rankAlive)
        XCTAssertNotNil(g.complete(id: UUID(), minutes: 1, target: .solo(.south), on: d.adding(1))!.rankAlive)
    }

    func testStreak() {
        var g = GameState()
        XCTAssertEqual(g.streak(today: d), 0)
        g.days = [20261228: 5, 20261229: 5, 20261230: 5]
        XCTAssertEqual(g.streak(today: d), 3)
        g.days[20261231] = 1
        XCTAssertEqual(g.streak(today: d), 4)
        XCTAssertEqual(g.streak(today: d.adding(2)), 0)
        XCTAssertEqual(g.studied(last: 7, endingAt: d), 16)
    }

    func testUnlocks() {
        var g = GameState()
        XCTAssertTrue(g.canPlay(.south, owned: Ownership()))
        XCTAssertFalse(g.canPlay(.snow, owned: Ownership([.all])))
        _ = g.complete(id: UUID(), minutes: 600, target: .solo(.south), on: d)
        XCTAssertTrue(g.canPlay(.snow, owned: Ownership()))
        XCTAssertFalse(g.canPlay(.desert, owned: Ownership()))
        XCTAssertTrue(g.canPlay(.desert, owned: Ownership([.islands])))
    }

    func testSaveAndLoad() throws {
        var g = GameState()
        _ = g.complete(id: UUID(), minutes: 25, target: .solo(.south), on: d)
        _ = g.nextDeco()
        XCTAssertEqual(try JSONDecoder().decode(GameState.self, from: JSONEncoder().encode(g)), g)
    }
}

final class ProductTests: XCTestCase {
    let yen: [Product: Decimal] = [.all: 2400, .islands: 1200, .noAds: 500, .islandSakura: 500, .islandCandy: 500, .islandVolcano: 500,
        .islandDesert: 500, .meteor: 300, .tsunami: 300, .extra: 200, .blackboard: 300, .sounds: 300, .goldName: 300, .decorations: 300, .details: 300,
        .charm: 250, .tip: 300]

    func testSeventeenProducts() {
        XCTAssertEqual(Product.allCases.count, 17)
        XCTAssertEqual(Set(Product.allCases.map(\.id)).count, 17)
        for p in Product.allCases { XCTAssertEqual(Product(id: p.id), p) }
        XCTAssertEqual(Product.everything.count, 13)
        XCTAssertEqual(Product.everything.reduce(Decimal(0)) { $0 + yen[$1]! }, 4800)
    }

    func testAllUnlocksEverythingButConsumables() {
        let o = Ownership([.all])
        for p in Product.everything + [.islands] { XCTAssertTrue(o.has(p), p.rawValue) }
        XCTAssertFalse(o.has(.charm))
        XCTAssertFalse(o.has(.tip))
    }

    func testIslandsUnlockOnlyIslands() {
        let o = Ownership([.islands])
        for p in Product.everything { XCTAssertEqual(o.has(p), Product.islandSet.contains(p), p.rawValue) }
        XCTAssertFalse(o.has(.all))
    }

    func testBundleIsHiddenWhenItLosesMoney() {
        XCTAssertTrue(Ownership().offersBundle(.islands) { self.yen[$0] })
        XCTAssertTrue(Ownership([.islandSakura]).offersBundle(.islands) { self.yen[$0] }) // 残り1500円
        XCTAssertFalse(Ownership([.islandSakura, .islandCandy]).offersBundle(.islands) { self.yen[$0] }) // 残り1000円
        XCTAssertFalse(Ownership([.islands, .noAds]).offersBundle(.all) { self.yen[$0] }) // 残り2300円
        XCTAssertFalse(Ownership([.all]).offersBundle(.islands) { self.yen[$0] })
        XCTAssertFalse(Ownership().offersBundle(.all) { _ in nil }) // 値段が取れないときは出さない
    }
}

final class AdPolicyTests: XCTestCase {
    let d = Day(20261231), c = AdPolicy.Config()

    func due(_ n: Int, _ p: AdPolicy = AdPolicy(), noAds: Bool = false, reward: Bool = false, fin: Bool = false, on: Day? = nil, c: AdPolicy.Config? = nil) -> Bool {
        p.interstitialDue(completions: n, noAds: noAds, watchedReward: reward, finishedIsland: fin, today: on ?? d, config: c ?? self.c)
    }

    func testEveryTimeFromThird() {
        XCTAssertEqual((1...5).map { due($0) }, [false, false, true, true, true])
        var half = c
        half.every = 2
        XCTAssertEqual((1...6).map { due($0, c: half) }, [false, false, true, false, true, false])
    }
    func testSkips() {
        XCTAssertFalse(due(4, noAds: true))
        XCTAssertFalse(due(4, reward: true))
        XCTAssertFalse(due(4, fin: true))
        var off = c
        off.enabled = false
        XCTAssertFalse(due(4, c: off))
    }
    func testFourPerDay() {
        var p = AdPolicy()
        for _ in 0..<3 { p.didShow(today: d) }
        XCTAssertTrue(due(10, p))
        p.didShow(today: d)
        XCTAssertFalse(due(10, p))
        XCTAssertTrue(due(10, p, on: d.adding(1)))
    }
    func testBanner() {
        XCTAssertFalse(AdPolicy().bannerAllowed(completions: 2, noAds: false, config: c))
        XCTAssertTrue(AdPolicy().bannerAllowed(completions: 3, noAds: false, config: c))
        XCTAssertFalse(AdPolicy().bannerAllowed(completions: 9, noAds: true, config: c))
    }
}
