import MetsubouCore
import SwiftUI

private enum Ink {
    static let red = Color(red: 0.824, green: 0.125, blue: 0.102)
    static let black = Color(red: 0.08, green: 0.08, blue: 0.08)
    static let grey = Color(red: 0.35, green: 0.35, blue: 0.35)
    static func mincho(_ size: CGFloat) -> Font { .custom("HiraMinProN-W6", size: size) }
}

private struct RedButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 22, weight: .heavy))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(configuration.isPressed ? Ink.black : Ink.red)
    }
}

private struct Rule: View {
    var weight: CGFloat = 1
    var body: some View { Ink.black.frame(height: weight) }
}

/// 判定を実機で確かめるための画面。
struct TrialRootView: View {
    let controller: SessionController
    @State private var book = TrialBook()
    @State private var minutes = 1

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            if controller.session != nil {
                if controller.countdown > 0 { countdown } else { TimerScreen(controller: controller) }
            } else if let r = controller.result {
                ResultScreen(result: r, book: book) { controller.dismissResult() }
            } else {
                home
            }
        }
        .foregroundStyle(Ink.black)
        .statusBarHidden(controller.session != nil && controller.countdown <= 0)
        .persistentSystemOverlays(controller.session != nil ? .hidden : .automatic)
        .onChange(of: controller.result, initial: true) { _, r in if let r { book.record(r) } }
    }

    private var countdown: some View {
        VStack(spacing: 14) {
            Text("\(Int(controller.countdown.rounded(.up)))").font(Ink.mincho(180)).foregroundStyle(Ink.red)
            Text("スマホを置いてください").font(.system(size: 22, weight: .heavy))
            Button("やめる") { controller.cancelCountdown() }
                .font(.system(size: 17, weight: .bold)).underline().frame(minWidth: 120, minHeight: 48)
        }
    }

    private var home: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("判定の試験").font(Ink.mincho(34)).padding(.horizontal, 16).padding(.top, 20)
                Text("試す項目を選んで始めると、結果が自動で数えられます。")
                    .font(.system(size: 15)).foregroundStyle(Ink.grey).padding(.horizontal, 16).padding(.vertical, 8)
                if !DeviceClock.hasPasscode {
                    Text("この端末はパスコードがないため、ロックも離脱として扱います。画面をつけたまま置いてください。")
                        .font(.system(size: 15, weight: .bold)).foregroundStyle(Ink.red).padding(16)
                }
                Rule(weight: 2)
                ForEach(TrialKind.allCases) { row($0) }
                HStack {
                    Text("集中する時間").font(.system(size: 17, weight: .bold))
                    Spacer()
                    Stepper(value: $minutes, in: 1...6000) { Text("\(minutes)分").font(Ink.mincho(30)) }.fixedSize()
                }
                .padding(16)
                HStack(spacing: 0) {
                    ForEach([1, 3, 25, 180], id: \.self) { m in
                        Button("\(m)分") { minutes = m }
                            .font(.system(size: 17, weight: .bold))
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(minutes == m ? .white : Ink.black)
                            .background(minutes == m ? Ink.black : .clear)
                            .overlay(Rectangle().stroke(Ink.black, lineWidth: 0.5))
                    }
                }
                Button("スマホを置いて始める") { Task { await controller.start(minutes: minutes) } }
                    .buttonStyle(RedButton())
                LogLinks(book: book)
            }
        }
    }

    private func row(_ k: TrialKind) -> some View {
        let s = book.score(k), on = book.kind == k
        return Button { book.kind = k } label: {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Rectangle().fill(on ? Ink.red : .clear).frame(width: 5)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.title).font(.system(size: 17, weight: .bold))
                        Text("正しい結果は\(k.expected)").font(.system(size: 13)).foregroundStyle(Ink.grey)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(s.ok) / \(k.goal)").font(.system(size: 17, weight: .heavy)).monospacedDigit()
                        if s.ng > 0 { Text("不合格 \(s.ng)").font(.system(size: 13, weight: .bold)).foregroundStyle(Ink.red) }
                    }
                    .padding(.trailing, 16)
                }
                .frame(minHeight: 58)
                Rule()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct LogLinks: View {
    let book: TrialBook
    @State private var showing = false
    @State private var asking = false

    var body: some View {
        HStack(spacing: 24) {
            Button("記録を見る") { showing = true }
            Button("集計を消す") { asking = true }
        }
        .font(.system(size: 17, weight: .bold)).underline().frame(maxWidth: .infinity, minHeight: 64)
        .confirmationDialog("集計と記録を消しますか", isPresented: $asking, titleVisibility: .visible) {
            Button("消す", role: .destructive) { book.reset(); JudgeLog.shared.clear() }
        }
        .sheet(isPresented: $showing) { LogScreen(book: book) }
    }
}

private struct LogScreen: View {
    let book: TrialBook
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let text = book.report + "\n\n" + JudgeLog.shared.text
        NavigationStack {
            ScrollView {
                Text(text).font(.system(size: 13)).textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(16)
            }
            .defaultScrollAnchor(.bottom)
            .navigationTitle("記録").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("閉じる") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { ShareLink("共有", item: text) }
            }
        }
    }
}

/// どこに触れても滅亡。指が触れた瞬間に効かせるため、離すのを待たない。
private struct TimerScreen: View {
    let controller: SessionController

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 8) {
                Text(clock).font(Ink.mincho(84)).monospacedDigit().foregroundStyle(Color(white: 0.8))
                Text("スマホを使うと滅亡します").font(.system(size: 16, weight: .bold)).foregroundStyle(Color(white: 0.6))
            }
            .accessibilityElement(children: .combine)
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in controller.touched() })
    }

    private var clock: String {
        let r = Int(controller.remaining.rounded(.up)), h = r / 3600, m = r / 60 % 60, s = r % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}

private struct ResultScreen: View {
    let result: SessionController.Result
    let book: TrialBook
    let close: () -> Void
    @State private var undone = false

    var body: some View {
        let ok = book.kind.passed(result)
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            Text(title).font(Ink.mincho(64)).foregroundStyle(Ink.red).padding(.horizontal, 16)
            Text(reason).font(.system(size: 17, weight: .bold)).padding(16)
            Rule(weight: 2)
            line("試した項目", book.kind.title)
            line("この項目の判定", undone ? "数えない" : ok ? "合格" : "不合格")
            line("ロックの観測", evidence)
            line("計った時間", String(format: "%d分%02d秒", Int(result.elapsed) / 60, Int(result.elapsed) % 60))
            Spacer()
            Button("この1回は数えない") { book.undoLast(ok: ok); undone = true }
                .font(.system(size: 17, weight: .bold)).underline().frame(maxWidth: .infinity, minHeight: 52).disabled(undone)
            Button("次を試す", action: close).buttonStyle(RedButton())
        }
    }

    private func line(_ a: String, _ b: String) -> some View {
        VStack(spacing: 0) {
            HStack { Text(a).foregroundStyle(Ink.grey); Spacer(); Text(b).fontWeight(.heavy).multilineTextAlignment(.trailing) }
                .font(.system(size: 16)).padding(.horizontal, 16).frame(minHeight: 52)
            Rule()
        }
    }

    private var title: String {
        switch result.verdict {
        case .completed: "完走"
        case .doomed: "滅亡"
        case .void: "無効"
        case .running: ""
        }
    }

    private var reason: String {
        switch result.verdict {
        case .completed: "時間まで守りきりました。"
        case .doomed(.touched): "画面に触ったため。"
        case .doomed(.leftApp): "ほかのアプリを開いたため。"
        case .doomed(.unlocked): "ロックを解除して、時間前に戻ったため。"
        case .doomed(.relaunched): "アプリを終了して、時間前に開き直したため。"
        case .void: "端末が再起動したため、この回は無かったことにします。"
        case .running: ""
        }
    }

    private var evidence: String {
        guard let a = result.session.away else { return "裏に回っていない" }
        let d = a.evidenceDelay.map { String(format: "(%.0f秒後)", $0) } ?? ""
        switch a.evidence {
        case .locked: return "ロック\(d)"
        case .leftSuspected: return "離脱の疑い\(d)"
        case .unknown: return "分からなかった"
        }
    }
}
