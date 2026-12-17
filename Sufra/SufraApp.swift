import SwiftUI

@main
struct SufraApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environment(\.layoutDirection, .rightToLeft)
                .tint(Theme.terra)
                .task {
                    await model.restore()
                    model.lockOnColdLaunch()
                }
        }
    }
}
