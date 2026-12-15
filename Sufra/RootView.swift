import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Group {
            if !model.booted {
                ZStack {
                    Theme.bg.ignoresSafeArea()
                    ProgressView().tint(Theme.terra)
                }
            } else if model.session != nil {
                NavigationStack { InventoryView() }
            } else {
                SignInView()
            }
        }
    }
}
