import SwiftUI

struct RootView: View {
    let model: AppModel

    private var timing: Bool { model.session.session != nil && model.session.countdown <= 0 }

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                WebScreen(model: model)
                if model.bannerOn, model.session.session == nil, model.adsStarted, Ads.bannerUnit != nil {
                    let size = BannerSlot.size(g.size.width).size
                    BannerSlot(width: g.size.width).frame(width: size.width, height: size.height).padding(.bottom, g.safeAreaInsets.bottom)
                }
                // 画面がまだ出ていない、または落ちたときも、残り時間だけは出す
                if timing, !model.webReady { PlainTimer(session: model.session) }
                if timing { TouchShield { model.session.touched(at: $0) } }
            }
            .ignoresSafeArea()
        }
        .background(.white)
        .statusBarHidden(timing)
        .persistentSystemOverlays(timing ? .hidden : .automatic)
        // 画面の端から通知センターなどを引き出す動きも、1回目はアプリが受け取る(触ったことになる)
        .defersSystemGestures(on: timing ? .all : [])
        .ignoresSafeArea(.keyboard)
    }
}

private struct PlainTimer: View {
    let session: SessionController

    var body: some View {
        let r = Int(session.remaining.rounded(.up)), h = r / 3600, m = r / 60 % 60, s = r % 60
        ZStack {
            Color.black
            VStack(spacing: 8) {
                Text(h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s))
                    .font(.custom("HiraMinProN-W6", size: 80)).monospacedDigit()
                Text("スマホを使うと滅亡します").font(.system(size: 16, weight: .bold)).opacity(0.7)
            }
            .foregroundStyle(.white)
        }
    }
}
