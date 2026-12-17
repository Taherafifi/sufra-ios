import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if !model.booted {
                ZStack {
                    Theme.bg.ignoresSafeArea()
                    ProgressView().tint(Theme.terra)
                }
            } else if model.session != nil && model.member?.role == "officer" {
                NavigationStack { OfficerView() }
            } else if model.session != nil && model.member == nil {
                JoinBattalionView()
            } else if model.session != nil {
                // Five tabs, and iOS only gives five before it turns the sixth into its own
                // More list. الرئيسية carries اليومية's day close as a pushed screen, and
                // everything else lives in المزيد.
                TabView {
                    NavigationStack { HomeView() }
                        .tabItem { Label("الرئيسية", systemImage: "house") }
                    NavigationStack { PurchasesView() }
                        .tabItem { Label("المشتريات", systemImage: "cart") }
                    NavigationStack { MealsView() }
                        .tabItem { Label("الوجبات", systemImage: "fork.knife") }
                    NavigationStack { InventoryView() }
                        .tabItem { Label("المخزون", systemImage: "shippingbox") }
                    NavigationStack { MoreView() }
                        .tabItem { Label("المزيد", systemImage: "ellipsis.circle") }
                }
            } else {
                SignInView()
            }
        }
        // the lock covers every screen, the chat included. While the app is not in front the
        // cover stands in for it, so the app switcher's snapshot holds none of the document —
        // and coming back only removes the cover, it never asks for anything.
        .overlay {
            if model.locked {
                LockScreen()
            } else if scenePhase != .active {
                PrivacyCover()
            }
        }
    }
}
