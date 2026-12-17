import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    /// طريقة العرض. المخزون is the tab the simple layout gives up; the six destinations it keeps
    /// are الرئيسية والوجبات والمشتريات والمزيد، وجوّه المزيد الحساب والتحصيل.
    @AppStorage(AppMode.storeKey) private var simple = false

    /// The gate itself is a pure function so it can be tested: see RootGate.
    private var gate: RootGate.Screen {
        RootGate.screen(hasSession: model.session != nil,
                        memberState: model.memberState,
                        role: model.member?.role)
    }

    var body: some View {
        Group {
            if !model.booted {
                centered(ProgressView().tint(Theme.terra))
            } else {
                switch gate {
                case .signIn:
                    SignInView()
                case .loading:
                    centered(VStack(spacing: 10) {
                        ProgressView().tint(Theme.terra)
                        Text("بنتأكد من حسابك في الكتيبة...")
                            .font(.system(size: 13)).foregroundColor(Theme.muted)
                    })
                case .failed:
                    memberUnknown
                case .join:
                    JoinBattalionView()
                case .officer:
                    NavigationStack { OfficerView() }
                case .manager:
                    managerTabs
                }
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

    /// Five tabs, and iOS only gives five before it turns the sixth into its own More list.
    /// الرئيسية carries اليومية's day close as a pushed screen, and everything else lives in المزيد.
    /// In the simple layout المخزون drops out and المزيد keeps three rows, which is the web's short
    /// nav order.
    private var managerTabs: some View {
        TabView {
            NavigationStack { HomeView() }
                .tabItem { Label("الرئيسية", systemImage: "house") }
            NavigationStack { PurchasesView() }
                .tabItem { Label("المشتريات", systemImage: "cart") }
            NavigationStack { MealsView() }
                .tabItem { Label("الوجبات", systemImage: "fork.knife") }
            if !simple {
                NavigationStack { InventoryView() }
                    .tabItem { Label("المخزون", systemImage: "shippingbox") }
            }
            NavigationStack { MoreView() }
                .tabItem { Label("المزيد", systemImage: "ellipsis.circle") }
        }
    }

    /// The member row could not be fetched. Nothing opens until it can: the manager's screens are
    /// the whole battalion, and an officer must never land on them by accident.
    private var memberUnknown: some View {
        centered(VStack(spacing: 14) {
            Text("مش عارفين نتأكد من حسابك في الكتيبة")
                .font(.system(size: 16, weight: .bold)).foregroundColor(Theme.label)
            Text("النت قطع قبل ما نعرف انت مسؤول ولا ضابط، فمفيش شاشات هتفتح لحد ما نتأكد.")
                .font(.system(size: 12)).foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
            if let err = model.error {
                Text(err).font(.system(size: 11)).foregroundColor(Theme.red)
                    .multilineTextAlignment(.center)
            }
            PrimaryButton(title: model.loading ? "بيحاول..." : "جرّب تاني", enabled: !model.loading) {
                Task { await model.loadInventory() }
            }
            Button("خروج من الحساب") { model.signOut() }
                .font(.system(size: 13)).foregroundColor(Theme.muted)
        }
        .padding(24))
    }

    private func centered<C: View>(_ content: C) -> some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            content
        }
    }
}
