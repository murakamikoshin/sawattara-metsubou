import XCTest
@testable import MetsubouCore

/// ルールを1行ずつ確かめる。
final class SessionJudgeTests: XCTestCase {
    let judge = SessionJudge()

    func at(_ t: Double, boot: String? = "A") -> ClockReading { ClockReading(mono: 1000 + t, bootID: boot) }

    /// 25分のタイマー。計り始めは t=0(カウントダウンは t=-10 から)
    func session(minutes: Int = 25, boot: String? = "A", left: Double? = nil, sure: Bool = true) -> FocusSession {
        var s = FocusSession(minutes: minutes, now: at(-10, boot: boot), countdown: 10, date: Date(timeIntervalSince1970: 0))
        if let left { XCTAssertEqual(s.leave(at: 1000 + left, onCall: false), .left); s.left?.sure = sure }
        return s
    }
    let before = 600.0, after = 1600.0

    // MARK: 画面に触る
    func testTouch() {
        XCTAssertEqual(judge.judge(session(), .touch, now: at(before)), .doomed(.touched))
        XCTAssertEqual(judge.judge(session(), .touch, now: at(0)), .doomed(.touched))
        XCTAssertEqual(judge.judge(session(), .touch, now: at(1499.9)), .doomed(.touched))
        XCTAssertEqual(judge.judge(session(), .touch, now: at(1500)), .completed)
    }
    func testTick() {
        XCTAssertEqual(judge.judge(session(), .tick, now: at(before)), .running)
        XCTAssertEqual(judge.judge(session(), .tick, now: at(1500)), .completed)
    }

    // MARK: アプリから離れる(ほかのアプリ、通知、ロック)
    func testLeavingDoomsWheneverYouReturn() {
        for sure in [true, false] {
            for t in [61, before, after, 90_000] {
                XCTAssertEqual(judge.judge(session(left: 60, sure: sure), .returned, now: at(t)), .doomed(.leftApp))
                XCTAssertEqual(judge.judge(session(left: 60, sure: sure), .relaunched, now: at(t)), .doomed(.leftApp))
            }
        }
    }
    func testLeavingOneSecondBeforeEndDooms() {
        XCTAssertEqual(judge.judge(session(left: 1499), .returned, now: at(after)), .doomed(.leftApp))
    }
    func testLeavingAfterEndIsFine() {
        var s = session()
        XCTAssertEqual(s.leave(at: 1000 + 1500, onCall: false), .fine)
        XCTAssertEqual(judge.judge(s, .returned, now: at(after)), .completed)
    }
    func testInactiveOnlyNeverDooms() {
        // 着信の表示や電池の警告で止まっただけなら、離れた記録は無い
        XCTAssertEqual(judge.judge(session(), .returned, now: at(before)), .running)
    }

    // MARK: 電話
    func testAnsweringACallCountsUpToThere() {
        var s = session()
        XCTAssertEqual(s.leave(at: 1000 + 605, onCall: true), .cut)
        XCTAssertEqual(s.minutes, 10)
        for e: SessionEvent in [.returned, .relaunched] {
            for t in [700, after] { XCTAssertEqual(judge.judge(s, e, now: at(t)), .completed) }
            XCTAssertEqual(judge.judge(s, e, now: at(after, boot: "B")), .completed)
        }
    }
    func testAnsweringWithinAMinuteIsVoid() {
        var s = session()
        XCTAssertEqual(s.leave(at: 1000 + 40, onCall: true), .cut)
        XCTAssertEqual(judge.judge(s, .returned, now: at(700)), .void)
    }

    // MARK: カウントダウン
    func testCountdownHasNoPenalty() {
        XCTAssertEqual(judge.judge(session(), .touch, now: at(-3)), .running)
        XCTAssertEqual(judge.judge(session(), .relaunched, now: at(-1)), .void)
        var s = session()
        XCTAssertEqual(s.leave(at: 1000 - 3, onCall: false), .cancelled)
        XCTAssertEqual(s.leave(at: 1000 - 3, onCall: true), .cancelled)
        XCTAssertNil(s.left)
    }

    // MARK: 開き直しと再起動
    func testRelaunch() {
        XCTAssertEqual(judge.judge(session(), .relaunched, now: at(before)), .doomed(.relaunched))
        XCTAssertEqual(judge.judge(session(), .relaunched, now: at(after)), .completed)
    }
    func testRebootVoids() {
        for e: SessionEvent in [.tick, .touch, .returned, .relaunched] {
            for t in [before, after] {
                XCTAssertEqual(judge.judge(session(), e, now: at(t, boot: "B")), .void)
                // 電池切れの途中で裏に回っただけなら、滅亡にしない
                XCTAssertEqual(judge.judge(session(left: 60, sure: false), e, now: at(t, boot: "B")), .void)
                // 離れたあとで再起動しても、逃げられない
                XCTAssertEqual(judge.judge(session(left: 60), e, now: at(t, boot: "B")), .doomed(.leftApp))
            }
        }
    }
    func testRebootWithoutBootID() {
        XCTAssertEqual(judge.judge(session(boot: nil), .relaunched, now: ClockReading(mono: 30, bootID: nil)), .void)
        XCTAssertEqual(judge.judge(session(boot: nil), .returned, now: at(after, boot: nil)), .completed)
    }

    // MARK: 長さと保存
    func testAnyLength() {
        XCTAssertEqual(session(minutes: 0).minutes, 1)
        let long = session(minutes: 3000)
        XCTAssertEqual(judge.judge(long, .tick, now: at(179_999)), .running)
        XCTAssertEqual(judge.judge(long, .tick, now: at(180_000)), .completed)
    }
    func testSurvivesSaving() throws {
        let s = session(left: 60)
        XCTAssertEqual(try JSONDecoder().decode(FocusSession.self, from: JSONEncoder().encode(s)), s)
    }
}
