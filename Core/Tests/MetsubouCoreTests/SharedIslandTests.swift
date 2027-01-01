import XCTest
@testable import MetsubouCore

final class SharedIslandTests: XCTestCase {
    let d = Day(20261231), t = Date(timeIntervalSince1970: 0)

    func testAdding() {
        var s = SharedIsland(code: "12345678", members: ["a": .init(name: 1), "b": .init(name: 2)], active: t)
        s = s.adding(25, by: "a", name: 1, on: d).adding(60, by: "b", name: 2, on: d).adding(5, by: "a", name: 1, on: d)
        XCTAssertEqual([s.minutes, s.minutes(of: "a"), s.minutes(of: "b"), s.today(of: "a", on: d)], [90, 30, 60, 30])
        XCTAssertEqual(s.today(of: "a", on: d.adding(1)), 0)
    }
    func testDoomResetsEveryone() {
        var s = SharedIsland(code: "12345678", members: ["a": .init(name: 1), "b": .init(name: 2)], active: t).adding(25, by: "a", name: 1, on: d)
        s.epoch += 1
        s.minutes = 0
        XCTAssertEqual(s.minutes(of: "a"), 0)
        // 滅亡のあとに終わった仲間の時間は、やり直した島に入る
        s = s.adding(40, by: "b", name: 2, on: d)
        XCTAssertEqual([s.minutes, s.minutes(of: "b"), s.minutes(of: "a")], [40, 40, 0])
    }
    func testStopsAtGoal() {
        let s = SharedIsland(code: "12345678", minutes: 1790, members: ["a": .init(name: 1)], active: t).adding(25, by: "a", name: 1, on: d)
        XCTAssertEqual(s.minutes, 1800)
    }
    func testSleep() {
        let s = SharedIsland(code: "12345678", active: t)
        XCTAssertFalse(s.isAsleep(now: t.addingTimeInterval(14 * 86400)))
        XCTAssertTrue(s.isAsleep(now: t.addingTimeInterval(14 * 86400 + 1)))
    }
    func testCode() {
        XCTAssertTrue(SharedIsland.isCode("48271936"))
        for c in ["4827193", "4827 1936", "４８２７１９３６", "4827193a"] { XCTAssertFalse(SharedIsland.isCode(c), c) }
    }
    func testNickname() throws {
        for w in ["こしん", "コーシン", "Koshin01", "ヴヴヴヴヴヴヴヴ", "♪♪♪♪♪♪♪♪", "ぁ", "がぱっょー・!?"] {
            let n = try Shikona.encode(w).get()
            XCTAssertEqual(Shikona.name(n), w)
            for g in [false, true] {
                let r = try XCTUnwrap(Shikona.decode(Shikona.context(name: n, gold: g)))
                XCTAssertEqual(r.name, n)
                XCTAssertEqual(r.gold, g)
            }
        }
        XCTAssertEqual(Shikona.name(try Shikona.encode(" ｺｰｼﾝ！ ").get()), "コーシン!")
        XCTAssertEqual(Shikona.encode("  "), .failure(.empty))
        XCTAssertEqual(Shikona.encode("あいうえおかきくけ"), .failure(.tooLong))
        XCTAssertEqual(Shikona.encode("恒紳"), .failure(.badLetter))
        XCTAssertEqual(Shikona.encode("シ・ネ"), .failure(.notAllowed))
        XCTAssertEqual(Shikona.encode("FUCK"), .failure(.notAllowed))
        XCTAssertNoThrow(try Shikona.encode("たのしね").get())
        XCTAssertEqual(Set(Shikona.letters).count, Shikona.letters.count)
        for bad in [Int.max, .min, .min + 1, 0] { _ = Shikona.name(bad); _ = Shikona.decode(bad) }
    }
    func testShikona() {
        XCTAssertEqual(Shikona.count, 144)
        XCTAssertEqual(Shikona.name(0), "眠い机")
        XCTAssertEqual(Shikona.name(143), "速いえんぴつ")
        for i in [0, 77, 143] {
            for g in [true, false] {
                let r = Shikona.decode(Shikona.context(name: i, gold: g))!
                XCTAssertEqual(r.name, i)
                XCTAssertEqual(r.gold, g)
            }
        }
        XCTAssertNil(Shikona.decode(0))
    }
}
