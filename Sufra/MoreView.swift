import SwiftUI

/// المزيد: the door to everything that is not one of the four daily tabs, grouped the way
/// the spec groups them so every screen has one home and people learn where it lives.
/// Keeping this a real screen (instead of a sixth tab) means the tab bar never collapses
/// into iOS's automatic «More» list, and every pushed screen keeps the native back gesture.
struct MoreView: View {
    @EnvironmentObject var model: AppModel

    /// طريقة العرض: the simple layout keeps three rows here, the full one keeps them all.
    @AppStorage(AppMode.storeKey) private var simple = false
    @AppStorage(ThemeChoice.storeKey) private var theme = ThemeChoice.system.rawValue

    var body: some View {
        ScreenList("more.root") {
            if simple {
                simpleLinks
            } else {
                fullLinks
            }
            appearance
        }
        .navigationTitle("المزيد")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// المظهر: three options, and the one he picks is the one the app opens with next time.
    private var appearance: some View {
        Section {
            Picker("المظهر", selection: $theme) {
                ForEach(ThemeChoice.allCases) { choice in
                    Text(choice.label).tag(choice.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Theme.card)
        } header: {
            header("المظهر")
        } footer: {
            Text("«سيستم» بيمشي على إعداد الموبايل، وبيتغيّر معاه لو الموبايل اتغيّر والتطبيق مفتوح.")
                .font(.system(size: 11)).foregroundColor(Theme.muted)
                .listRowBackground(Color.clear)
        }
    }

    /// The simple layout: the two screens that lost their tab, and الإعدادات, which is the only way
    /// back to everything else.
    @ViewBuilder
    private var simpleLinks: some View {
        Section {
            link(AccountsView(), icon: "function", title: "الحساب",
                 subtitle: accountsSubtitle, id: "more.accounts")
            link(CollectionView(), icon: "tray.and.arrow.down", title: "التحصيل",
                 subtitle: collectionSubtitle, id: "more.collection")
        } header: {
            header("الأساسي")
        }
        .listRowBackground(Theme.card)

        Section {
            link(SettingsView(), icon: "slider.horizontal.3", title: "الإعدادات",
                 subtitle: "أساسي الميس والنسخة وطريقة العرض والتنبيهات", id: "more.settings")
        } header: {
            header("الإعدادات")
        }
        .listRowBackground(Theme.card)

        Section {
            Text("باقي الشاشات متخفية في الوضع المبسّط. ترجّعها من الإعدادات ← طريقة العرض.")
                .font(.system(size: 11)).foregroundColor(Theme.muted)
                .listRowBackground(Color.clear)
        }
    }

    /// Everything the app has, in the four groups the spec gives them.
    @ViewBuilder
    private var fullLinks: some View {
        Section {
            link(OfficersView(), icon: "person.2", title: "الضباط",
                 subtitle: rosterSubtitle, id: "more.officers")
            link(AccountsView(), icon: "function", title: "الحساب",
                 subtitle: accountsSubtitle, id: "more.accounts")
            link(HandoversView(), icon: "arrow.left.arrow.right", title: "التسليم",
                 subtitle: "تسليم الميس من ضابط لضابط", id: "more.handovers")
            link(CollectionView(), icon: "tray.and.arrow.down", title: "التحصيل",
                 subtitle: collectionSubtitle, id: "more.collection")
            link(MiscView(), icon: "bag", title: "النثريات",
                 subtitle: "المتاح والمتبقي والمستهلك", id: "more.misc")
            link(PeopleView(), icon: "person.text.rectangle", title: "حساب الأشخاص",
                 subtitle: "معاه، عليه، وعجزه", id: "more.people")
            link(CustodyHandoverView(), icon: "hand.raised", title: "تسليم ميس",
                 subtitle: "تسليم اللي في إيدك لحد تاني", id: "more.custodyhandover")
        } header: {
            header("فلوس الضباط والحسابات")
        }
        .listRowBackground(Theme.card)

        Section {
            link(CashBookView(), icon: "book.closed", title: "دفتر الخزنة",
                 subtitle: "الحركة والرصيد بعد كل سطر", id: "more.cashbook")
            link(NewMovementView(), icon: "plus.square.on.square", title: "حركة جديدة",
                 subtitle: "قيد بطرفين", id: "more.movement")
            link(SpendView(), icon: "banknote", title: "مصروف",
                 subtitle: "فلوس خارجة من الخزنة", id: "more.spend")
            link(PaymentRequestsView(), icon: "checkmark.seal", title: "طلبات السداد",
                 subtitle: "سداد الضباط بإيصال تحويل", id: "more.payrequests")
            link(MembersView(), icon: "person.badge.key", title: "الدعوات والأعضاء",
                 subtitle: "دعوة الضباط والنواب وفصلهم", id: "more.members")
            link(StatementsView(), icon: "paperplane", title: "إرسال الكشوف",
                 subtitle: "كشف كل ضابط وعلامة إنه اتبعت", id: "more.statements")
            link(IssuesView(), icon: "arrow.up.bin", title: "الصرف",
                 subtitle: issueSubtitle, id: "more.issues")
            link(SuppliersView(), icon: "shippingbox.and.arrow.backward", title: "الموردين والعهد",
                 subtitle: suppliersSubtitle, id: "more.suppliers")
            link(TasksView(), icon: "wrench.and.screwdriver", title: "المهمات",
                 subtitle: "أجهزة وأدوات وحالتها", id: "more.tasks")
        } header: {
            header("الخزنة والحركات")
        }
        .listRowBackground(Theme.card)

        Section {
            link(ArchiveView(), icon: "archivebox", title: "الأرشيف",
                 subtitle: "الشهور المقفولة واعتمادها", id: "more.archive")
            link(MonthCloseView(), icon: "lock", title: "قفل الشهر",
                 subtitle: "معالج القفل بالترتيب", id: "more.monthclose")
            link(ClosingView(), icon: "equal.circle", title: "التقفيل",
                 subtitle: "فين راح كل جنيه", id: "more.closing")
        } header: {
            header("الشهر والتقفيل")
        }
        .listRowBackground(Theme.card)

        Section {
            link(MonitorView(), icon: "checkmark.shield", title: "المراقبة",
                 subtitle: monitorSubtitle, id: "more.monitor")
            link(LogView(), icon: "clock.arrow.circlepath", title: "السجل",
                 subtitle: "مين عمل إيه وامتى", id: "more.log")
            link(AuditView(), icon: "checklist", title: "مراجعة الأرقام",
                 subtitle: "البرنامج بيراجع أرقامه", id: "more.audit")
            link(ReferencesView(), icon: "book.pages", title: "المراجع",
                 subtitle: "قواعد بتلف على كل البيانات", id: "more.references")
            link(GuideView(), icon: "questionmark.circle", title: "الدليل",
                 subtitle: "شرح الشاشات والقواعد", id: "more.guide")
            link(DeviceCheckView(), icon: "iphone.gen2", title: "فحص الجهاز",
                 subtitle: "التخزين والصور والمشاركة", id: "more.devicecheck")
            link(ComplaintsView(), icon: "exclamationmark.bubble", title: "سجل الشكاوى",
                 subtitle: "الشكاوى والاعتراضات وردودها", id: "more.complaints")
        } header: {
            header("المراقبة والصحة")
        }
        .listRowBackground(Theme.card)

        Section {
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
            link(AccountView(), icon: "person.crop.circle", title: "حسابي",
                 subtitle: (model.member?.displayName ?? "—") + " · " + (model.member?.roleArabic ?? ""),
                 id: "more.account")
            link(SettingsView(), icon: "slider.horizontal.3", title: "الإعدادات",
                 subtitle: "أساسي الميس والنسخة وطريقة العرض والتنبيهات", id: "more.settings")
            link(PrivacyView(), icon: "lock.shield", title: "الخصوصية",
                 subtitle: "اللي بيتخزن وحذف الحساب", id: "more.privacy")
            link(OpeningBalanceView(), icon: "flag.checkered", title: "رصيد البداية",
                 subtitle: "اللي موجود فعلاً النهاردة", id: "more.opening")
            link(OpenBooksView(), icon: "books.vertical", title: "بداية الحساب",
                 subtitle: "فتح الكتب بقيد مزدوج", id: "more.openbooks")
        } header: {
            header("الإعدادات والبداية")
        }
        .listRowBackground(Theme.card)
    }

    private func link<Destination: View>(_ destination: Destination, icon: String,
                                         title: String, subtitle: String, id: String) -> some View {
        NavigationLink { destination } label: {
            row(icon: icon, title: title, subtitle: subtitle)
        }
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
