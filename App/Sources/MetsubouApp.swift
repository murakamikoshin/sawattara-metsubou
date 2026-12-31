import SwiftUI

@main
struct MetsubouApp: App {
    @State private var controller = SessionController()

    var body: some Scene {
        WindowGroup {
            TrialRootView(controller: controller)
                .preferredColorScheme(.light)
        }
    }
}
