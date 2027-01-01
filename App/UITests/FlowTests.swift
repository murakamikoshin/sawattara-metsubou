import XCTest

/// 本物のアプリをシミュレーターで動かし、ひと通り触る。落ちないことと、判定の結果が画面に届くことを見る。
final class FlowTests: XCTestCase {
    private let app = XCUIApplication(), board = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    private var stage = ""

    override func setUp() { continueAfterFailure = false }

    func testFlow() {
        app.launch()
        need("はじめる", 90); sleep(8); alive(); shot("title")
        for _ in 0..<3 where !button("記録").exists { button("はじめる").tap(); _ = button("記録").waitForExistence(timeout: 20) }
        shot("home")
        for n in ["記録", "番付", "島", "売店", "設定"] { tap(n); sleep(3); shot(n); tap("閉じる") }

        // 触ったら滅亡
        oneMinute(); begin(); app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        need("無人島からやり直す", 90); shot("doom"); tap("無人島からやり直す")

        // 触らなければ完走。広告の準備もここで初めて動く
        begin(); need("次の時間を決める", 150); shot("done"); tap("次の時間を決める")
        sleep(5); allow(); sleep(10); alive(); shot("after")

        // ほかへ移ったまま時間が過ぎても、滅亡。裏にいる間に決まって、知らせが出る
        begin(); XCUIDevice.shared.press(.home); sleep(85); app.activate()
        need("無人島からやり直す", 90); shot("left"); tap("無人島からやり直す")

        // 途中で閉じたら滅亡
        begin(); app.terminate(); sleep(2); app.launch()
        need("無人島からやり直す", 120); shot("relaunched")
    }

    private func button(_ n: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label == %@", n)).firstMatch }
    private func need(_ n: String, _ t: TimeInterval = 60) { if !button(n).waitForExistence(timeout: t) { let b = app.buttons.allElementsBoundByIndex.filter(\.isHittable).prefix(8).map(\.label).joined(separator: " / "); shot("missing"); XCTFail("ボタンが出ない: \(n) 段階=\(stage) 出ているもの=\(b)") } }
    private func tap(_ n: String) { need(n); button(n).tap() }
    private func alive() { XCTAssertEqual(app.state, .runningForeground, "落ちた") }
    private func allow() {
        for n in ["許可", "Allow", "アプリにトラッキングしないように要求", "Ask App Not to Track"] { let b = board.buttons[n]; if b.exists { b.tap(); sleep(1) } }
    }
    private func oneMinute() {
        tap("時間を数字で入力"); let f = app.textFields.firstMatch
        XCTAssertTrue(f.waitForExistence(timeout: 20), "時間の欄が出ない")
        f.tap(); f.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "1"); tap("決定")
    }
    /// 始めて、10秒のカウントダウンが終わるまで待つ
    private func begin() {
        tap("スマホを置いて集中"); if button("わかった").waitForExistence(timeout: 5) { button("わかった").tap() }
        sleep(4); allow(); sleep(13); alive(); shot("timer")
    }
    private func shot(_ n: String) { stage = n; let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
}
