import XCTest
@testable import MetsubouCore

/// 仕様書「ルール」「判定の作り方」の表を、1行ずつ確かめる。
final class SessionJudgeTests: XCTestCase {
    let judge = SessionJudge()

    func at(_ t: Double, boot: String? = "A") -> ClockReading { ClockReading(mono: 1000 + t, bootID: boot) }

    /// 25分のタイマー。計り始めは t=0(カウントダウンは t=-10 から)
    func session(minutes: Int = 25, passcode: Bool = true, boot: String? = "A", quick: Bool = true, away: Away? = nil) -> FocusSession {
        var s = FocusSession(minutes: minutes, now: at(-10, boot: boot), countdown: 10, date: Date(timeIntervalSince1970: 0), hasPasscode: passcode, locksAtOnce: quick)
        s.away = away
        return s
    }
    func away(_ e: Away.Evidence, from t: Double = 60, call: Bool = false) -> Away {
        Away(beganAt: 1000 + t, evidence: e, callSeen: call)
    }
    let before = 600.0, after = 1600.0

    // MARK: 画面がついている間
    func testTouchBeforeEndDooms() { XCTAssertEqual(judge.judge(session(), .touch, now: at(before)), .doomed(.touched)) }
    func testTouchAtFirstMomentDooms() { XCTAssertEqual(judge.judge(session(), .touch, now: at(0)), .doomed(.touched)) }
    func testTouchJustBeforeEndDooms() { XCTAssertEqual(judge.judge(session(), .touch, now: at(1499.9)), .doomed(.touched)) }
    func testTouchAtEndIsCompletion() { XCTAssertEqual(judge.judge(session(), .touch, now: at(1500)), .completed) }
    func testTick() {
        XCTAssertEqual(judge.judge(session(), .tick, now: at(before)), .running)
        XCTAssertEqual(judge.judge(session(), .tick, now: at(1500)), .completed)
    }

    // MARK: 時間前に戻った
    func testReturnBeforeEndAfterLockDooms() {
        XCTAssertEqual(judge.judge(session(away: away(.locked)), .returned, now: at(before)), .doomed(.unlocked))
    }
    func testReturnBeforeEndAfterLeaveDooms() {
        XCTAssertEqual(judge.judge(session(away: away(.leftSuspected)), .returned, now: at(before)), .doomed(.leftApp))
        XCTAssertEqual(judge.judge(session(away: away(.unknown)), .returned, now: at(before)), .doomed(.leftApp))
    }
    func testReturnBeforeEndWithCallContinues() {
        for e in [Away.Evidence.unknown, .locked, .leftSuspected] {
            XCTAssertEqual(judge.judge(session(away: away(e, call: true)), .returned, now: at(before)), .running)
        }
    }
    func testInactiveOnlyNeverDooms() {
        // 通知センターや着信で inactive になっただけなら、裏に回った記録は無い
        XCTAssertEqual(judge.judge(session(), .returned, now: at(before)), .running)
    }

    // MARK: 時間後に戻った
    func testReturnAfterEndLockedCompletes() {
        XCTAssertEqual(judge.judge(session(away: away(.locked)), .returned, now: at(after)), .completed)
    }
    func testReturnAfterEndSuspected() {
        XCTAssertEqual(judge.judge(session(away: away(.leftSuspected)), .returned, now: at(after)), .doomed(.leftApp))
        XCTAssertEqual(judge.judge(session(quick: false, away: away(.leftSuspected)), .returned, now: at(after)), .completed, "ロックが遅れて見える端末では言い切らない")
    }
    func testUsedAfterUnlock() {
        var s = session(away: away(.locked))
        s.note(.usedAfterUnlock, at: 1300)
        XCTAssertEqual(judge.judge(s, .returned, now: at(after)), .doomed(.leftApp))
        XCTAssertEqual(judge.judge(s, .relaunched, now: at(after)), .doomed(.leftApp))
    }
    func testLeavingIsFinal() {
        // 通知からほかのアプリへ飛び、しばらく使ってからロックしても、取り消せない
        var s = session(away: away(.leftSuspected))
        s.note(.locked, at: 1400)
        s.noteCall()
        XCTAssertEqual(judge.judge(s, .returned, now: at(after)), .doomed(.leftApp))
        var c = session(away: away(.unknown))
        c.noteCall()
        c.note(.leftSuspected, at: 1090)
        XCTAssertFalse(c.leftForSure)
    }
    func testOldSaveWithoutNewField() throws {
        var j = try JSONSerialization.jsonObject(with: JSONEncoder().encode(session())) as! [String: Any]
        j["locksAtOnce"] = nil
        XCTAssertNil(try JSONDecoder().decode(FocusSession.self, from: JSONSerialization.data(withJSONObject: j)).locksAtOnce)
    }
    func testReturnAfterEndUnknownIsSafe() {
        XCTAssertEqual(judge.judge(session(away: away(.unknown)), .returned, now: at(after)), .completed)
    }
    func testReturnAfterEndWithCallCompletes() {
        XCTAssertEqual(judge.judge(session(away: away(.leftSuspected, call: true)), .returned, now: at(after)), .completed)
    }
    func testLeavingAfterEndIsFine() {
        XCTAssertEqual(judge.judge(session(away: away(.leftSuspected, from: 1505)), .returned, now: at(after)), .completed)
    }

    // MARK: 開き直し
    func testRelaunch() {
        XCTAssertEqual(judge.judge(session(away: away(.leftSuspected)), .relaunched, now: at(before)), .doomed(.leftApp))
        XCTAssertEqual(judge.judge(session(), .relaunched, now: at(before)), .doomed(.relaunched))
        XCTAssertEqual(judge.judge(session(away: away(.locked)), .relaunched, now: at(after)), .completed)
        XCTAssertEqual(judge.judge(session(), .relaunched, now: at(after)), .completed)
    }

    // MARK: 再起動
    func testRebootVoidsWhateverHappened() {
        for e: SessionEvent in [.tick, .touch, .returned, .relaunched] {
            for t in [before, after] {
                XCTAssertEqual(judge.judge(session(away: away(.leftSuspected)), e, now: at(t, boot: "B")), .void)
            }
        }
    }
    func testRebootWithoutBootID() {
        let s = session(boot: nil, away: away(.locked))
        XCTAssertEqual(judge.judge(s, .relaunched, now: ClockReading(mono: 30, bootID: nil)), .void)
        XCTAssertEqual(judge.judge(s, .returned, now: at(after, boot: nil)), .completed)
    }

    // MARK: カウントダウン
    func testCountdownHasNoPenalty() {
        XCTAssertEqual(judge.judge(session(), .touch, now: at(-3)), .running)
        XCTAssertEqual(judge.judge(session(away: away(.locked, from: -5)), .returned, now: at(-1)), .running)
        XCTAssertEqual(judge.judge(session(), .relaunched, now: at(-1)), .void)
    }
    func testLockDuringCountdownThenFinish() {
        XCTAssertEqual(judge.judge(session(away: away(.locked, from: -5)), .returned, now: at(after)), .completed)
    }

    // MARK: パスコードなし
    func testNoPasscode() {
        XCTAssertEqual(judge.judge(session(passcode: false, away: away(.leftSuspected)), .returned, now: at(after)), .doomed(.leftApp))
        XCTAssertEqual(judge.judge(session(passcode: false, away: away(.leftSuspected, call: true)), .returned, now: at(after)), .completed)
        XCTAssertEqual(judge.judge(session(passcode: false), .tick, now: at(after)), .completed)
    }

    // MARK: 証拠の重なり
    func testLockEvidenceWins() {
        var a = Away(beganAt: 100)
        a.note(.leftSuspected, at: 128)
        a.note(.locked, at: 135)
        XCTAssertEqual(a.evidence, .locked)
        XCTAssertEqual(a.evidenceDelay, 35)
        a.note(.leftSuspected, at: 140)
        XCTAssertEqual(a.evidence, .locked)
    }

    // MARK: 長さ
    func testAnyLength() {
        XCTAssertEqual(session(minutes: 0).minutes, 1)
        let long = session(minutes: 3000)
        XCTAssertEqual(judge.judge(long, .tick, now: at(179_999)), .running)
        XCTAssertEqual(judge.judge(long, .tick, now: at(180_000)), .completed)
    }
    func testSurvivesSaving() throws {
        let s = session(away: away(.locked, call: true))
        XCTAssertEqual(try JSONDecoder().decode(FocusSession.self, from: JSONEncoder().encode(s)), s)
    }
}
