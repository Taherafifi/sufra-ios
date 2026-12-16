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
            } else if model.session != nil && model.member?.role == "officer" {
                NavigationStack { OfficerView() }
            } else if model.session != nil {
                TabView {
                    NavigationStack { InventoryView() }
                        .tabItem { Label("المخزون", systemImage: "shippingbox") }
                    NavigationStack { DailyCloseView() }
                        .tabItem { Label("اليومية", systemImage: "banknote") }
                    NavigationStack { PurchasesView() }
                        .tabItem { Label("المشتريات", systemImage: "cart") }
                    NavigationStack { MealsView() }
                        .tabItem { Label("الوجبات", systemImage: "fork.knife") }
                    NavigationStack { MonitorView() }
                        .tabItem { Label("المراقبة", systemImage: "checkmark.shield") }
                    NavigationStack { LogView() }
                        .tabItem { Label("السجل", systemImage: "clock.arrow.circlepath") }
                }
            } else {
                SignInView()
            }
        }
    }
}
