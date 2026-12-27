import SwiftUI

/// المزيد: the door to everything that is not one of the four daily tabs, grouped the way
/// the spec groups them so every screen has one home and people learn where it lives.
/// Keeping this a real screen (instead of a sixth tab) means the tab bar never collapses
/// into iOS's automatic «More» list, and every pushed screen keeps the native back gesture.
/// One row, one route.
///
/// Every row here used to be its own `NavigationLink { destination }`, and a list arms all of them
/// at once: one tap pushed the whole screen's worth of screens, so الضباط، الحساب and تقفيل اليوم
/// could not be reached at all and the back stack had to be popped nine deep.
///
/// The way out was a single `picked` route and `.navigationDestination(isPresented:)`, and that was
/// worse in a quieter way: the destination closure is built from the body the modifier captured, so
/// it read `picked` as it was *before* the tap. The first tap pushed an empty screen, and from then
/// on every tap opened the row tapped before it — the row under the finger and the screen that
/// opened were one tap apart. A value-based link with one `navigationDestination(for:)` carries the
/// route inside the link itself, so the screen that opens is the row that was tapped.
enum MoreRoute: Hashable {
    case officers, accounts, handovers, collection, misc, people, custody, cashbook,
         spend, requests, members, statements, issues, suppliers, tasks,
         archive, monthClose, closing, monitor, log, audit, references, guide, device,
         complaints, account, settings, privacy, opening, openBooks
}

struct MoreView: View {
    @EnvironmentObject var model: AppModel

    /// طريقة العرض: the simple layout keeps three rows here, the full one keeps them all.
    @AppStorage(AppMode.storeKey) private var simple = false
    @AppStorage(ThemeChoice.storeKey) private var theme = ThemeChoice.system.rawValue

    /// المزيد's stack. The rows append a route to `path` and the stack pushes exactly that one;
    /// a `NavigationLink` inside one of the cards could not do that, because a List arms every link
    /// in the same row at once and one tap pushed the whole card's worth of screens.
    ///
    /// The path is owned by `RootView`, like every other tab's: re-tapping the open tab empties it
    /// and the screen keeps its identity. Rebuilding the screen instead is what killed the app on
    /// iOS 18.6 (runs #498 and #499).
    @Binding var path: [MoreRoute]

    /// عدّاد إعادة الدوس. **الليست بترجع لفوق لما يتغيّر**، من غير ما الشاشة تتبني من أولها:
    /// `backToMoreTop()` في التست بيدوس التاب وبيستنى الليست ترجع لأولها (ران #501 — «الضباط»
    /// و«الصرف» مالقوا مكان برّه الشريطين لأن السكرول فضل زي ما هو).
    var resetToken: Int = 0

    /// الليست دي هي أول حاجة في المزيد، فالسكرول لأولها = السكرول لأول الليست.
    private static let topAnchor = "more.top"

    /// the list of document entries that could not be read (item 113)
    @State private var showRejected = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScreenList("more.root") {
                    if simple {
                        simpleLinks.id(MoreView.topAnchor)
                    } else {
                        fullLinks.id(MoreView.topAnchor)
                    }
                    appearance
                }
                .navigationDestination(for: MoreRoute.self) { route in
                    destination(route)
                }
                // كل صف في المزيد بيفتح شاشة: التنفيذ بيفضّي بانر الخطأ بتاع الشاشة اللي فاتت (E1)
                .onChange(of: path) { _ in model.error = nil }
                // إعادة دوس التاب: المسار بيتفرّغ في `RootView` (بترجع لجذر المزيد)، والليست
                // بترجع لفوق من هنا. من غير السطرين دول الشاشة بتفضل على موضع سكرولها القديم.
                .onChange(of: resetToken) { _ in
                    proxy.scrollTo(MoreView.topAnchor, anchor: .top)
                }
                .sheet(isPresented: $showRejected) {
                    RejectedRowsSheet(entries: model.doc.rejected)
                }
                .navigationTitle("المزيد")
                .navigationBarTitleDisplayMode(.inline)
                // the header band is opaque: rows scrolling under a transparent bar read as cut off,
                // which is what the first row looked like in his recording
                .toolbarBackground(Theme.bg, for: .navigationBar)
                .toolbarBackground(.visible, for: .navigationBar)
            }
        }
    }

    /// The screen a route names. One place, so a row cannot open something the switch does not
    /// know about.
    @ViewBuilder
    private func destination(_ route: MoreRoute) -> some View {
        switch route {
        case .officers: OfficersView()
        case .accounts: AccountsView()
        case .handovers: HandoversView()
        case .collection: CollectionView()
        case .misc: MiscView()
        case .people: PeopleView()
        case .custody: CustodyHandoverView()
        case .cashbook: CashBookView()
        case .spend: SpendView()
        case .requests: PaymentRequestsView()
        case .members: MembersView()
        case .statements: StatementsView()
        case .issues: IssuesView()
        case .suppliers: SuppliersView()
        case .tasks: TasksView()
        case .archive: ArchiveView()
        case .monthClose: MonthCloseView()
        case .closing: ClosingView()
        case .monitor: MonitorView()
        case .log: LogView()
        case .audit: AuditView()
        case .references: ReferencesView()
        case .guide: GuideView()
        case .device: DeviceCheckView()
        case .complaints: ComplaintsView()
        case .account: AccountView()
        case .settings: SettingsView()
        case .privacy: PrivacyView()
        case .opening: OpeningBalanceView()
        case .openBooks: OpenBooksView()
        }
    }

    /// المظهر: three options, and the one he picks is the one the app opens with next time.
    private var appearance: some View {
        KitSection {
            Picker("المظهر", selection: $theme) {
                ForEach(ThemeChoice.allCases) { choice in
                    Text(choice.label).tag(choice.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Theme.card)
            Text("«سيستم» بيمشي على إعداد الموبايل، وبيتغيّر معاه لو الموبايل اتغيّر والتطبيق مفتوح.")
                .font(.system(size: 11)).foregroundColor(Theme.muted)
                .listRowBackground(Theme.card)
        }

    }

    /// The simple layout: the two screens that lost their tab, and الإعدادات, which is the only way
    /// back to everything else.
    @ViewBuilder
    private var simpleLinks: some View {
        KitSection {
            link(.accounts, icon: "function", title: "الحساب",
                 subtitle: accountsSubtitle, id: "more.accounts")
            link(.collection, icon: "tray.and.arrow.down", title: "التحصيل",
                 subtitle: collectionSubtitle, id: "more.collection")
        }

        .listRowBackground(Theme.card)

        KitSection {
            link(.settings, icon: "slider.horizontal.3", title: "الإعدادات",
                 subtitle: "أساسي الميس والنسخة وطريقة العرض والتنبيهات", id: "more.settings")
            // signing out lives in حسابي, and the simple layout used to drop it: a deputy in the
            // simple layout had no way out of the account except switching layouts first (١٩٣)
            link(.account, icon: "person.crop.circle", title: "حسابي",
                 subtitle: "بياناتك والخروج من الحساب", id: "more.account")
        }

        .listRowBackground(Theme.card)

        KitSection {
            Text("باقي الشاشات متخفية في الوضع المبسّط. ترجّعها من الإعدادات ← طريقة العرض.")
                .font(.system(size: 11)).foregroundColor(Theme.muted)
                .listRowBackground(Color.clear)
        }

    }

    /// Everything the app has, in the four groups the spec gives them.
    @ViewBuilder
    private var fullLinks: some View {
        KitSection {
            link(.officers, icon: "person.2", title: "الضباط",
                 subtitle: rosterSubtitle, id: "more.officers")
            link(.accounts, icon: "function", title: "الحساب",
                 subtitle: accountsSubtitle, id: "more.accounts")
            link(.handovers, icon: "arrow.left.arrow.right", title: "التسليم",
                 subtitle: "تسليم الميس من ضابط لضابط", id: "more.handovers")
            link(.collection, icon: "tray.and.arrow.down", title: "التحصيل",
                 subtitle: collectionSubtitle, id: "more.collection")
            link(.misc, icon: "bag", title: "النثريات",
                 subtitle: "المتاح والمتبقي والمستهلك", id: "more.misc")
            link(.people, icon: "person.text.rectangle", title: "حساب الأشخاص",
                 subtitle: "معاه، عليه، وعجزه", id: "more.people")
            link(.custody, icon: "hand.raised", title: "تسليم ميس",
                 subtitle: "تسليم اللي في إيدك لحد تاني", id: "more.custodyhandover")
        }

        .listRowBackground(Theme.card)

        KitSection {
            link(.cashbook, icon: "book.closed", title: "دفتر الخزنة",
                 subtitle: "الحركة والرصيد بعد كل سطر", id: "more.cashbook")
            link(.spend, icon: "banknote", title: "مصروف",
                 subtitle: "فلوس خارجة من الخزنة", id: "more.spend")
            link(.requests, icon: "checkmark.seal", title: "طلبات السداد",
                 subtitle: "سداد الضباط بإيصال تحويل", id: "more.payrequests")
            link(.members, icon: "person.badge.key", title: "الدعوات والأعضاء",
                 subtitle: "دعوة الضباط والنواب وفصلهم", id: "more.members")
            link(.statements, icon: "paperplane", title: "إرسال الكشوف",
                 subtitle: "كشف كل ضابط وعلامة إنه اتبعت", id: "more.statements")
            link(.issues, icon: "arrow.up.bin", title: "الصرف",
                 subtitle: issueSubtitle, id: "more.issues")
            link(.suppliers, icon: "shippingbox.and.arrow.backward", title: "الموردين والعهد",
                 subtitle: suppliersSubtitle, id: "more.suppliers")
            link(.tasks, icon: "wrench.and.screwdriver", title: "المهمات",
                 subtitle: "أجهزة وأدوات وحالتها", id: "more.tasks")
        }

        .listRowBackground(Theme.card)

        KitSection {
            link(.archive, icon: "archivebox", title: "الأرشيف",
                 subtitle: "الشهور المقفولة واعتمادها", id: "more.archive")
            link(.monthClose, icon: "lock", title: "قفل الشهر",
                 subtitle: "معالج القفل بالترتيب", id: "more.monthclose")
            link(.closing, icon: "equal.circle", title: "التقفيل",
                 subtitle: "فين راح كل جنيه", id: "more.closing")
        }

        .listRowBackground(Theme.card)

        KitSection {
            link(.monitor, icon: "checkmark.shield", title: "المراقبة",
                 subtitle: monitorSubtitle, id: "more.monitor")
            link(.log, icon: "clock.arrow.circlepath", title: "السجل",
                 subtitle: "مين عمل إيه وامتى", id: "more.log")
            link(.audit, icon: "checklist", title: "مراجعة الأرقام",
                 subtitle: "البرنامج بيراجع أرقامه", id: "more.audit")
            link(.references, icon: "book.pages", title: "المراجع",
                 subtitle: "قواعد بتلف على كل البيانات", id: "more.references")
            link(.guide, icon: "questionmark.circle", title: "الدليل",
                 subtitle: "شرح الشاشات والقواعد", id: "more.guide")
            link(.device, icon: "iphone.gen2", title: "فحص الجهاز",
                 subtitle: "التخزين والصور والمشاركة", id: "more.devicecheck")
            link(.complaints, icon: "exclamationmark.bubble", title: "سجل الشكاوى",
                 subtitle: "الشكاوى والاعتراضات وردودها", id: "more.complaints")
        }

        .listRowBackground(Theme.card)

        KitSection {
            HStack {
                Text("الكتيبة")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.muted)
                Spacer()
                Text(model.member?.battalionName ?? "—")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
            }
            if !Config.mayWrite(battalionID: model.battalionID) {
                Text(Config.readOnlyNote)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.red)
            }
            // A line, not a banner: a document with a row nobody could read is rare, and a banner
            // over الرئيسية would be a daily nag for something that happened once. It shows only
            // when there is something to show, and it opens the list — a warning with no detail
            // behind it is a warning people learn to ignore (item 113).
            if model.doc.rejectedRows > 0 {
                Button { showRejected = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                        Text("فيه " + Theme.number(Double(model.doc.rejectedRows))
                             + " سطر في المستند مش مقروء. دوس تشوفه.")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.red)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("more.rejectedRows")
            }
            link(.account, icon: "person.crop.circle", title: "حسابي",
                 subtitle: (model.member?.displayName ?? "—") + " · " + (model.member?.roleArabic ?? ""),
                 id: "more.account")
            link(.settings, icon: "slider.horizontal.3", title: "الإعدادات",
                 subtitle: "أساسي الميس والنسخة وطريقة العرض والتنبيهات", id: "more.settings")
            link(.privacy, icon: "lock.shield", title: "الخصوصية",
                 subtitle: "اللي بيتخزن وحذف الحساب", id: "more.privacy")
            link(.opening, icon: "flag.checkered", title: "رصيد البداية",
                 subtitle: "اللي موجود فعلاً النهاردة", id: "more.opening")
            link(.openBooks, icon: "books.vertical", title: "بداية الحساب",
                 subtitle: "فتح الكتب بقيد مزدوج", id: "more.openbooks")
        }

        .listRowBackground(Theme.card)
    }

    /// One row, one push. A Button rather than a `NavigationLink`: the cards group several rows into
    /// a single List row, and a List arms every link in that row at once, so tapping «حسابي» used to
    /// push the rest of its card behind it and back had to be pressed once per screen.
    private func link(_ route: MoreRoute, icon: String,
                      title: String, subtitle: String, id: String) -> some View {
        Button { path.append(route) } label: {
            row(icon: icon, title: title, subtitle: subtitle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        // borderless: الكارت الواحد بيشيل صف فيه عشر زرار. صف واحد بأكتر من زرار plain بيخلي
        // الصف ياخد اللمسة، و٤ صفوف من ٣١ كانت بتتداس ومابتنفتحش (ران #127)
        .buttonStyle(.borderless)
        .accessibilityIdentifier(id)
    }

    private var rosterSubtitle: String {
        let count = model.doc.officers.count
        if count == 0 { return "ضيف الضباط الأول" }
        let short = RosterEngine.totalShortfall(model.doc)
        return short > 0.005
            ? "\(count) ضابط · ناقص \(Theme.number(short)) أساسي الميس"
            : "\(count) ضابط · مفيش نواقص"
    }

    private var accountsSubtitle: String {
        let accounts = BalanceEngine.accounts(model.doc)
        if accounts.rows.isEmpty { return "ضيف الضباط الأول" }
        let totals = StatementEngine.totals(accounts)
        return "المتبقي على الضباط " + Theme.number(totals.due)
    }

    private var collectionSubtitle: String {
        let accounts = BalanceEngine.accounts(model.doc)
        let due = accounts.rows.reduce(0.0) { $0 + max(0, $1.standing) }
        return due > 0.005 ? "متبقي \(Theme.number(due)) على الضباط" : "مفيش متبقي"
    }

    private var suppliersSubtitle: String {
        let total = BalanceEngine.debts(model.doc).values.reduce(0.0) { $0 + max(0, $1) }
        return total > 0.005 ? "مستحق \(Theme.number(total)) للموردين" : "مفيش مستحقات"
    }

    private var issueSubtitle: String {
        let rows = IssueEngine.rows(model.doc)
        if rows.isEmpty { return "لسه مفيش صرف" }
        return "\(rows.count) صنف في رصيد الصرف"
    }

    private var monitorSubtitle: String {
        let findings = MonitorEngine.findings(model.doc, today: model.today)
        if findings.isEmpty { return "كل حاجة مظبوطة" }
        return "\(findings.count) حاجة محتاجة انتباهك"
    }

    private func header(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.terra)
    }

    private func row(icon: String, title: String, subtitle: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundColor(Theme.terra)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
        }
        .padding(.vertical, 2)
    }
}

/// The entries that could not be read, one line each, so the warning in المزيد leads somewhere
/// (item 113). Nothing here fixes the document: it names what is wrong, and the fix stays his.
struct RejectedRowsSheet: View {
    let entries: [RejectedEntry]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.label)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Text(entry.position)
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                        .listRowBackground(Theme.card)
                    }
                } footer: {
                    Text("السطور دي موجودة في المستند بس التطبيق مش قادر يقراها، فمش داخلة في أي حساب. مفيش حاجة اتشالت: التطبيق بيسيبها زي ما هي وما بيكتبش فوقها.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("سطور مش مقروءة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تمام") { dismiss() }
                }
            }
        }
    }
}
