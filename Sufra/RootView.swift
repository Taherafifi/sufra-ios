import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    /// طريقة العرض. المخزون is the tab the simple layout gives up; the six destinations it keeps
    /// are الرئيسية والوجبات والمشتريات والمزيد، وجوّه المزيد الحساب والتحصيل.
    @AppStorage(AppMode.storeKey) private var simple = false

    /// The tab selection, exposed to the screens: a finding that names الوجبات has to show الوجبات,
    /// with the tab bar saying so.
    @StateObject private var router = TabRouter()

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
                VStack(spacing: 0) {
                    noticeBanner
                    gateContent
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

    @ViewBuilder private var gateContent: some View {
        if let tooNew = model.documentTooNew {
            documentTooNew(tooNew)
        } else {
                switch gate {
                case .signIn:
                    SignInView()
                case .loading:
                    checkingScreen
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

    /// A document written by a newer build: no screen is drawn at all, because the figures they
    /// would draw are the ones this build knows about and the rest of the document is not missing,
    /// it is unknown (item 40). The refusal used to arrive at the first write, after he had read
    /// the numbers.
    private func documentTooNew(_ number: Int) -> some View {
        centered(VStack(spacing: 14) {
            Text("المستند مكتوب بنسخة أحدث من التطبيق")
                .font(.system(size: 16, weight: .bold)).foregroundColor(Theme.label)
                .multilineTextAlignment(.center)
            Text("رقم شكل المستند " + Theme.number(Double(number))
                 + "، والتطبيق ده بيعرف لحد " + Theme.number(Double(DocSchema.current))
                 + ". مش هيفتح شاشات على مستند ناقص عنده، ومش هيكتب فوقه.")
                .font(.system(size: 12)).foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
            PrimaryButton(title: model.loading ? "بيحاول..." : "جرّب تاني", enabled: !model.loading) {
                Task { await model.loadInventory() }
            }
            .accessibilityIdentifier("root.documentTooNewRetry")
        }
        .padding(28))
    }

    /// One quiet line about what just happened, above whatever he landed on. It is not an error and
    /// it is not styled like one: the signup that turned out to be an account that already existed
    /// is the case it exists for, and the man has to read it once.
    @ViewBuilder private var noticeBanner: some View {
        if let notice = model.notice, gate == .officer || gate == .manager || gate == .join {
            HStack(alignment: .top, spacing: 10) {
                Text(notice)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.label)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                Button {
                    model.notice = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("root.noticeDismiss")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Theme.card2)
            .overlay(alignment: .bottom) { Hairline() }
            .accessibilityIdentifier("root.notice")
        }
    }

    /// Five tabs, and iOS only gives five before it turns the sixth into its own More list.
    /// الرئيسية carries اليومية's day close as a pushed screen, and everything else lives in المزيد.
    /// In the simple layout المخزون drops out and المزيد keeps three rows, which is the web's short
    /// nav order.
    private var managerTabs: some View {
        VStack(spacing: 0) {
            staleBanner
            ZStack(alignment: .bottom) {
                TabView(selection: $router.tab) {
                    // HomeView carries its own stack, like MoreView: its tiles append a route to a
                    // path, which is what makes one tap open one screen.
                    HomeView()
                        .toolbar(.hidden, for: .tabBar)
                        .tabItem { Label("الرئيسية", systemImage: "house") }
                        .tag(RootTab.home)
                    NavigationStack { PurchasesView() }
                        .toolbar(.hidden, for: .tabBar)
                        .tabItem { Label("المشتريات", systemImage: "cart") }
                        .tag(RootTab.purchases)
                    NavigationStack { MealsView() }
                        .toolbar(.hidden, for: .tabBar)
                        .tabItem { Label("الوجبات", systemImage: "fork.knife") }
                        .tag(RootTab.meals)
                    if !simple {
                        NavigationStack { InventoryView() }
                            .toolbar(.hidden, for: .tabBar)
                            .tabItem { Label("المخزون", systemImage: "shippingbox") }
                            .tag(RootTab.stock)
                    }
                    // MoreView carries its own stack: its rows append a route to a path, which is
                    // what makes one tap open one screen.
                    MoreView()
                        .toolbar(.hidden, for: .tabBar)
                        .tabItem { Label("المزيد", systemImage: "ellipsis.circle") }
                        .tag(RootTab.more)
                }
                .environmentObject(router)
                // الشريط المرسوم بدل شريط النظام: كبسولة معتمة، أيقونات مخططة عنابي، وكبسولة رملية
                // حوالين الأيقونة والاسم للتاب المفتوح. شريط النظام بيتخفي في كل تاب فوق.
                DesignedTabBar(selection: $router.tab, simple: simple)
            }
        }
    }

    /// A save was refused because somebody else wrote the document first. The way out is a button,
    /// not a gesture he has to know: it loads the new document and clears itself.
    @ViewBuilder private var staleBanner: some View {
        if model.staleVersion {
            HStack(spacing: 10) {
                Text("فيه تعديل جديد من حد تاني")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer()
                Button("حمّل الجديد") {
                    Task { await model.reloadNow() }
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.terra)
                .accessibilityIdentifier("root.staleReload")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(Theme.gold.opacity(0.18))
        }
    }

    /// How long the gate waits for the member row before it says something.
    private static let checkDeadline: UInt64 = 12
    /// Set when the deadline has passed and the gate is still waiting.
    @State private var checkExpired = false

    /// «بنتأكد من حسابك في الكتيبة...» — with a deadline.
    ///
    /// A spinner with no deadline is how a brand-new officer got stuck for ever: the signup answers,
    /// the member row is not written yet, and the gate waits on a state nothing was going to change.
    /// The model now asks again a few times; this view gives that a ceiling, and after it the screen
    /// says what it is waiting for and offers the two ways forward.
    private var checkingScreen: some View {
        centered(VStack(spacing: 12) {
            if checkExpired {
                Text("لسه بنتأكد من حسابك في الكتيبة")
                    .font(.system(size: 16, weight: .bold)).foregroundColor(Theme.label)
                Text("السيرفر ما جاوبش على السؤال اللي بيسأل: الحساب ده مربوط بضابط ولا لسه؟ لحد ما يجاوب، مفيش شاشة بتفتح.")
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
            } else {
                ProgressView().tint(Theme.terra)
                Text("بنتأكد من حسابك في الكتيبة...")
                    .font(.system(size: 13)).foregroundColor(Theme.muted)
            }
        }
        .padding(24)
        .task(id: model.memberState) {
            checkExpired = false
            try? await Task.sleep(nanoseconds: Self.checkDeadline * 1_000_000_000)
            if model.memberState == .loading { checkExpired = true }
        })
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
