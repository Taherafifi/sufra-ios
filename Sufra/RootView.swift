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

    /// الشريط العايم بيتشال والكيبورد مفتوح (بند ٣٩٠): بيقف فوق الكيبورد ويغطي الكارت اللي بيتكتب
    /// فيه. الشاشة اللي فيها كيبورد بتطلبه من `EnvironmentValues.tabBarHidden`.
    @State private var barHidden = false

    /// مسار كل تاب ملك التاب، مش الشاشة اللي جواه: الدوسة على تاب مفتوح بترجّع مساره لأوله،
    /// والشاشة الجذر بتفضل زي ما هي. الرجوع بالهوية كان بيبني الشاشة من أولها: السكرول بيرجع
    /// فوق، واللي مكتوب في البحث بيتفضى، والتحميل بيبدأ من جديد.
    @State private var purchasesPath = NavigationPath()
    @State private var mealsPath: [MealsRoute] = []
    @State private var stockPath: [StockRoute] = []
    @State private var morePath: [MoreRoute] = []

    /// The gate itself is a pure function so it can be tested: see RootGate.
    private var gate: RootGate.Screen {
        RootGate.screen(hasSession: model.session != nil,
                        memberState: model.memberState,
                        role: model.member?.role,
                        status: model.member?.status)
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
                case .discharged:
                    dischargedScreen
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
                // تاب بيتداس وهو مفتوح بيرجع لأول شاشة: المشتريات والوجبات والمخزون والمزيد
                // بيملكوا مسارهم فبيرجعوا بتفريغ المسار. الرئيسية لسه بترجع بهويتها على الاستاك.
                TabView(selection: $router.tab) {
                    // HomeView carries its own stack, like MoreView: its tiles append a route to a
                    // path, which is what makes one tap open one screen.
                    HomeView()
                        .id("tab.home.\(router.resetCount(.home))")
                        // إعادة دوس التاب المفتوح بترجّع للجذر: الشاشة بتتبني من أولها، فمسارها
                        // ما بيتغيّرش وonChange بتاعه ما بيشتغلش — البانر بيتفضّى من هنا
                        .onChange(of: router.resetCount(.home)) { _ in clearError() }
                        .toolbar(.hidden, for: .tabBar)
                        .tabItem { Label("الرئيسية", systemImage: "house") }
                        .tag(RootTab.home)
                    // المشتريات مابتفتحش شاشات بالـpush النهاردة (كل شاشاتها شيتات)، والمسار
                    // موجود ومملوك للتاب، فأي شاشة تتفتح بالـpush جوّاه بتبقى على مسار التاب.
                    NavigationStack(path: $purchasesPath) {
                        PurchasesView()
                    }
                    // أي دوسة جوه التاب أو رجوع لجذره تنقل: البانر بيخص الشاشة اللي كتبته
                    .onChange(of: purchasesPath) { _ in clearError() }
                    .onChange(of: router.resetCount(.purchases)) { _ in
                        purchasesPath = NavigationPath()
                        clearError()
                    }
                    .toolbar(.hidden, for: .tabBar)
                    .tabItem { Label("المشتريات", systemImage: "cart") }
                    .tag(RootTab.purchases)
                    NavigationStack(path: $mealsPath) {
                        MealsView()
                    }
                    .onChange(of: mealsPath) { _ in clearError() }
                    .onChange(of: router.resetCount(.meals)) { _ in
                        mealsPath.removeAll()
                        clearError()
                    }
                    .toolbar(.hidden, for: .tabBar)
                    .tabItem { Label("الوجبات", systemImage: "fork.knife") }
                    .tag(RootTab.meals)
                    if !simple {
                        NavigationStack(path: $stockPath) {
                            InventoryView(tabPath: $stockPath)
                        }
                        .onChange(of: stockPath) { _ in clearError() }
                        .onChange(of: router.resetCount(.stock)) { _ in
                            stockPath.removeAll()
                            clearError()
                        }
                        .toolbar(.hidden, for: .tabBar)
                        .tabItem { Label("المخزون", systemImage: "shippingbox") }
                        .tag(RootTab.stock)
                    }
                    // MoreView carries its own stack: its rows append a route to a path, which is
                    // what makes one tap open one screen. المسار ملك التاب زي المشتريات والوجبات
                    // والمخزون: إعادة الدوس بتفرّغه، والشاشة بتحتفظ بهويتها.
                    //
                    // **الهوية كانت بتقتل التطبيق على iOS 18.6.** `.id("tab.more.\(resetCount))`
                    // كانت بتهدّ الـNavigationStack وتبنيه تاني وهو التاب المفتوح، والتطبيق كان
                    // بيقفل بعد ٠.٣٤ ثانية من الدوسة التانية — ٢/٢ (ران #498 و#499 على ١٨.٦)،
                    // ونفس الدوسة على 26.2 بتمرّ عادي (ران #497). التفريغ بيعمل نفس المطلوب
                    // («الدوسة التانية ترجّعك لأول شاشة») من غير ما يهدّ حاجة.
                    MoreView(path: $morePath, resetToken: router.resetCount(.more))
                        .onChange(of: router.resetCount(.more)) { _ in
                            morePath.removeAll()
                            clearError()
                        }
                        .toolbar(.hidden, for: .tabBar)
                        .tabItem { Label("المزيد", systemImage: "ellipsis.circle") }
                        .tag(RootTab.more)
                }
                .environmentObject(router)
                // شاشة فيها كيبورد تقدر تشيل الشريط: بيقف فوق الكيبورد ويغطي اللي بيتكتب تحته.
                .environment(\.tabBarHidden, $barHidden)
                // تغيير التاب تنقل: رسالة شاشة تانية ما تفضلش واقفة فوق شاشة مش بتاعتها.
                // `notice` و«فيه تعديل جديد» مقصود إنهم يعدّوا الشاشات، فمش هنا.
                .onChange(of: router.tab) { _ in clearError() }
                // الشريط المرسوم بدل شريط النظام: كبسولة معتمة، أيقونات مخططة عنابي، وكبسولة رملية
                // حوالين الأيقونة والاسم للتاب المفتوح. شريط النظام بيتخفي في كل تاب فوق.
                if !barHidden {
                    DesignedTabBar(selection: $router.tab, simple: simple,
                                   onRetap: { router.retap($0) })
                }
            }
        }
        // the simple layout drops المخزون: standing on a tab that is no longer there leaves the bar
        // with nothing open and the screen behind it unreachable (١٤٧)
        .onChange(of: simple) { isSimple in
            if isSimple { router.tab = TabChoice.afterHiding(.stock, from: router.tab) }
        }
        // coming back to the app is a sync point for the phone's own reminders (٣٩)
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                // الرجوع للمقدمة نقطة إعادة حساب لليوم (قرار 4)، قبل أي حاجة تانية
                model.refreshToday()
                Task { await model.syncReminders() }
            }
        }
    }

    /// بانر الخطأ بيخص الشاشة اللي كتبته: أي تنقل بيفضّيه (E1). اللي ييجي بعد التنقل بيفضل
    /// زي ما هو — التفريغ بيحصل لحظة التنقل بس، مش بيلغي اللي بعده.
    private func clearError() { model.error = nil }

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

    /// الشيت المفتوح على شاشة المفصول: انضمام بكود، أو مشاركة ملف بياناته.
    private enum DischargedSheet: Identifiable {
        case join
        case pick([MemberExport.Battalion])
        case share([URL])

        var id: String {
            switch self {
            case .join: return "join"
            case .pick: return "pick"
            case .share: return "share"
            }
        }
    }

    @State private var dischargedSheet: DischargedSheet?
    @State private var exporting = false
    @State private var exportProblem = ""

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

    /// A session whose account was discharged from the battalion. The row keeps its old role, and
    /// the server refuses every write it could try, so the screen says what happened instead of
    /// offering buttons that fail.
    ///
    /// A discharged account may join another battalion: the server moves his row over, flips the
    /// status back to active and clears the discharge stamps. So the way out of this screen is a
    /// code, and joining is the same `joinWithCode` the join screen uses — which already asks the
    /// server who he is again on the way back, so the gate leaves this screen by itself.
    private var dischargedScreen: some View {
        centered(VStack(spacing: 12) {
            Text("حسابك اتفصل من الكتيبة")
                .font(.system(size: 16, weight: .bold)).foregroundColor(Theme.label)
            Text("مش مسموح لك تشوف شاشات الكتيبة بعد الفصل. تقدر تنزّل بياناتك وتقراها من الملف، أو تنضم لكتيبة تانية بكود من مسؤولها. لو الفصل حصل بالغلط، كلّم مسؤول الكتيبة.")
                .font(.system(size: 12)).foregroundColor(Theme.muted)
                .multilineTextAlignment(.center)
            PrimaryButton(title: exporting ? "بنجهّز الملف..." : "نزّل بياناتي",
                          enabled: !exporting) {
                Task { await downloadMine() }
            }
            .accessibilityIdentifier("root.dischargedDownload")
            if !exportProblem.isEmpty {
                Text(exportProblem)
                    .font(.system(size: 11)).foregroundColor(Theme.red)
                    .multilineTextAlignment(.center)
            }
            PrimaryButton(title: "انضم بكود") { dischargedSheet = .join }
                .accessibilityIdentifier("root.dischargedJoin")
            Button("خروج من الحساب") { model.signOut() }
                .font(.system(size: 13)).foregroundColor(Theme.muted)
                .accessibilityIdentifier("root.dischargedSignOut")
        }
        .padding(24))
        .sheet(item: $dischargedSheet) { sheet in
            switch sheet {
            case .join:
                VStack(spacing: 0) {
                    HStack {
                        Spacer()
                        Button("إلغاء") { dischargedSheet = nil }
                            .font(.system(size: 13)).foregroundColor(Theme.muted)
                            .padding(.horizontal, 16).padding(.top, 12)
                            .accessibilityIdentifier("root.joinCancel")
                    }
                    JoinBattalionView()
                }
            case .pick(let battalions):
                battalionPicker(battalions)
            case .share(let urls):
                ShareSheet(items: urls) { _ in dischargedSheet = nil }
            }
        }
        // A successful join moves him into a battalion and the gate leaves this screen. Closing the
        // sheet on the way out keeps it from sitting over the battalion he just joined.
        // النموذج القديم بـبارامتر واحد: التطبيق بيتنشر على iOS 16، والنموذج ببارامترين iOS 17.
        .onChange(of: gate) { now in
            if now != .discharged { dischargedSheet = nil }
        }
    }

    /// كتيبة كتيبة: مفيش ملف بيجمع الكل، فالسؤال قبل التصدير. الاسم والمعرّف بس، مفيش بيانات.
    private func battalionPicker(_ battalions: [MemberExport.Battalion]) -> some View {
        VStack(spacing: 0) {
            HStack {
                Button("إلغاء") { dischargedSheet = nil }
                    .font(.system(size: 13)).foregroundColor(Theme.muted)
                Spacer()
                Text("اختار الكتيبة")
                    .font(.system(size: 15, weight: .semibold)).foregroundColor(Theme.label)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)

            List(battalions) { battalion in
                Button {
                    Task { await download(battalion.id) }
                } label: {
                    HStack {
                        Text(battalion.title).font(.system(size: 14)).foregroundColor(Theme.label)
                        Spacer()
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                    }
                }
                .accessibilityIdentifier("export.battalion." + battalion.id)
            }
        }
    }

    /// The two files, then the system share sheet. Nothing about the battalion is drawn on this
    /// screen: the export is read from the server into the files, and the files are what he reads.
    private func downloadMine() async {
        exporting = true
        defer { exporting = false }
        exportProblem = ""
        let list = await model.exportBattalions()
        if let problem = list.problem {
            exportProblem = problem
            return
        }
        switch MemberExport.choice(list.items) {
        case .nothing:
            exportProblem = "مفيش كتيبة مسجلة على حسابك، فمفيش بيانات نصدّرها."
        case .one(let battalion):
            await download(battalion.id)
        case .pick(let battalions):
            dischargedSheet = .pick(battalions)
        }
    }

    /// كتيبة واحدة: الملفين بتوعها وبس.
    private func download(_ battalionID: String) async {
        exporting = true
        defer { exporting = false }
        exportProblem = ""
        let result = await model.exportMyData(battalionID: battalionID)
        if let problem = result.problem {
            exportProblem = problem
            return
        }
        dischargedSheet = .share(result.urls)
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
