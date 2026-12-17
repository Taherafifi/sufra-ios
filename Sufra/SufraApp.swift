import SwiftUI

@main
struct SufraApp: App {
    @StateObject private var model = AppModel()

    /// The appearance he picked in المزيد. The root is where it is applied, so a sheet opened
    /// under any screen inherits it and «سيستم» follows the phone live.
    @AppStorage(ThemeChoice.storeKey) private var theme = ThemeChoice.system.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environment(\.layoutDirection, .rightToLeft)
                .tint(Theme.terra)
                .preferredColorScheme(ThemeChoice(rawValue: theme)?.colorScheme)
                .task {
                    await model.restore()
                    model.lockOnColdLaunch()
                }
        }
    }
}
