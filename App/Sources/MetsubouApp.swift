import BackgroundTasks
import SwiftUI

@main
struct MetsubouApp: App {
    private static let refresh = "com.koshin.metsubou.shared"
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .preferredColorScheme(.light)
                .onAppear { model.start(); JudgeLog.shared.trim() }
                .onOpenURL { model.open($0) }
        }
        .onChange(of: phase) { _, p in
            // 共同の島に入っている人だけ、仲間の滅亡をときどき見に行く。時刻はiOS任せ
            guard p == .background, model.wantsBackgroundCheck else { return }
            let r = BGAppRefreshTaskRequest(identifier: Self.refresh)
            r.earliestBeginDate = Date().addingTimeInterval(3 * 3600)
            try? BGTaskScheduler.shared.submit(r)
        }
        .backgroundTask(.appRefresh(Self.refresh)) { await model.backgroundCheck() }
    }
}
