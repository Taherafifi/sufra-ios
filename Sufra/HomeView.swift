import SwiftUI

/// الرئيسية: where the app opens, the same way the web app opens on it. The
/// numbers come from the engines the other screens use; anything the web app has
/// that this app cannot fill in yet is listed at the bottom, not invented.
/// The shortcuts grid's rows. A value carries no activation state, so one tap cannot arm the grid.
enum HomeRoute: Hashable {
    case dayClose, officers, accounts, collection, cashbook, suppliers, audit, monthClose, trash
}

struct HomeView: View {
    @EnvironmentObject var model: AppModel

    @State private var mealType = "l"

    @State private var showMealForm = false
    @State private var showBuyForm = false
    @State private var undoAsk = false
    @State private var showChat = false
    @State private var unread = 0
    /// the tour is offered on الرئيسية until he finishes it or skips it
    @AppStorage(TourEngine.storeKey) private var tourDone = false

    /// The one shortcut route waiting to be pushed. A grid of links inside a single List row is
    /// one row, and one tap arms the row rather than a tile: the last link in it won every time,
    /// so «الضباط» landed on «سلة المحذوفات». A button writes one value here and the sheet is
    /// pushed from that value, which cannot carry a second destination with it.
    @State private var picked: HomeRoute?

    /// Who is on leave today, and who is expected at the meal on screen.
    private var awayOfficers: [Officer] { AttendanceEngine.away(model.doc, model.today) }
    private var expectedIDs: [String] { AttendanceEngine.expected(model.doc, model.today, mealType) }
    private var expectedGuests: Double { AttendanceEngine.guests(model.doc, model.today, mealType) }

    private var snap: HomeSnapshot {
        HomeEngine.snapshot(model.doc, today: model.today, raw: model.rawDoc)
    }

    /// جولة سريعة: five steps for the first week, standing at the top of الرئيسية until he has
    /// walked it or skipped it. الدليل opens it again whenever he wants.
    @ViewBuilder
    private var tourSection: some View {
        if !tourDone {
            Section {
                NavigationLink {
                    TourView()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 15))
                            .foregroundColor(Theme.terra)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("جولة سريعة").font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Text("خمس خطوات لأول أسبوع: الضباط، المشتريات، الوجبة، التحصيل، قفل الشهر.")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("home.tour")
            }
        }
    }

    var body: some View {
        let s = snap
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                heroSection(s)
                tourSection
                todaySection(s)
                reviewSection(s)
                shortcutsSection
                periodSection(s)
                footerSection(s)
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("home.root")
            .navigationDestination(isPresented: Binding(
                get: { picked != nil },
                set: { if !$0 { picked = nil } }
            )) {
                if let picked { route(picked) }
            }
        }
        .navigationTitle("الرئيسية")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showChat = true } label: {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 16))
                            .foregroundColor(Theme.terra)
                        if unread > 0 {
                            Text("\(min(unread, 99))")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Theme.red)
                                .clipShape(Capsule())
                                .offset(x: 8, y: -8)
                        }
                    }
                }
                .accessibilityIdentifier("home.chat")
            }
        }
        .sheet(isPresented: $showChat) {
            ChatView()
        }
        .task { unread = await model.chatUnreadCount() }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { mealType = HomeEngine.nextMealType(model.doc, today: model.today) }
        .sheet(isPresented: $showMealForm) {
            MealFormView().environmentObject(model)
        }
        .sheet(isPresented: $showBuyForm) {
            BuyFormView().environmentObject(model)
        }
        .confirmationDialog("ترجع عن: \(s.undoLabel)", isPresented: $undoAsk, titleVisibility: .visible) {
            Button("تراجع", role: .destructive) { Task { await model.undoLast() } }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("هيرجع المستند لحالته قبل آخر عملية، والرجوع نفسه بيتسجل في السجل.")
        }
    }

    // MARK: hero

    private func heroSection(_ s: HomeSnapshot) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text("رصيد الخزنة")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.onPanel.opacity(0.85))
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(NumberText.plain(s.cash))
                        .font(.system(size: 40, weight: .heavy))
                        .environment(\.layoutDirection, .leftToRight)
                        .accessibilityIdentifier("home.cash")
                    Text("جنيه").font(.system(size: 13, weight: .semibold))
                }
                .foregroundColor(Theme.onPanel)

                HStack(spacing: 0) {
                    cell("متبقي على الضباط", s.owedByOfficers)
                    Divider().frame(height: 34).overlay(Theme.onPanel.opacity(0.25))
                    cell("مستحقات للموردين", s.supplierDebt)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    private func cell(_ label: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(Theme.onPanel.opacity(0.8))
            Text(NumberText.plain(value))
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Theme.onPanel)
                .environment(\.layoutDirection, .leftToRight)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: today

    private func todaySection(_ s: HomeSnapshot) -> some View {
        Section {
            Picker("", selection: $mealType) {
                ForEach(MealEngine.types, id: \.self) { t in
                    Text(MealEngine.typeLabel(t)).tag(t)
                }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Theme.card)

            if let meal = HomeEngine.mealOfType(model.doc, today: model.today, type: mealType) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(meal.name).font(.system(size: 15, weight: .semibold))
                    Text("\(NumberText.plain(FinanceEngine.perHead(meal))) للفرد · \(NumberText.plain(FinanceEngine.portions(meal))) آكل"
                         + (meal.sub ? " · مدعومة" : ""))
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                    Text("اتسجلت")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.green)
                }
                .padding(.vertical, 4)
                .listRowBackground(Theme.card)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(MealEngine.typeLabel(mealType)) لسه ما اتسجلش")
                        .font(.system(size: 15, weight: .semibold))
                    Text("سجّل الوجبة عشان تتخصم من المخزون وتتحسب على اللي أكل")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                    Button {
                        showMealForm = true
                    } label: {
                        Text("سجّل \(MealEngine.typeLabel(mealType))")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Theme.action)
                            .foregroundColor(Theme.onAction)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.registerMeal")
                }
                .padding(.vertical, 4)
                .listRowBackground(Theme.card)
            }

            HStack {
                Text("الموجودين").font(.system(size: 13)).foregroundColor(Theme.label)
                Spacer()
                Text("\(s.officerCount - awayOfficers.count) من \(s.officerCount)"
                     + (awayOfficers.isEmpty ? "" : " · \(awayOfficers.count) في إجازة"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                    .environment(\.layoutDirection, .leftToRight)
            }
            .listRowBackground(Theme.card)

            VStack(alignment: .leading, spacing: 3) {
                Text("الحضور المتوقع")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.muted)
                HStack {
                    Text("\(MealEngine.typeLabel(mealType)) · \(HomeEngine.dayLabel(model.today))")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.label)
                        .environment(\.layoutDirection, .leftToRight)
                    Spacer()
                    Text("\(expectedIDs.count) من \(s.officerCount)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.label)
                        .environment(\.layoutDirection, .leftToRight)
                }
                Text(expectedGuests > 0 ? "+\(Theme.number(expectedGuests)) ضيف متوقع" : "مفيش ضيوف")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .listRowBackground(Theme.card)
        } header: {
            header(HomeEngine.dayHeading(model.today))
        }
    }

    // MARK: review

    /// One review, one answer. There used to be two rows here: one counted the audit, the other
    /// counted stock and price alerts from their own source, so the same screen said «تمام» in green
    /// and «2» underneath it. المراقبة is the review — the stock and price warnings are findings in it
    /// now — so this row is the only answer, it counts what that screen holds, and it opens it.
    private func reviewSection(_ s: HomeSnapshot) -> some View {
        Section {
            NavigationLink {
                MonitorView()
            } label: {
                HStack {
                    Text("مراجعة البيانات").font(.system(size: 13))
                    Spacer()
                    Text(reviewAnswer(s))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(reviewColor(s))
                }
            }
            .accessibilityIdentifier("home.monitor")
        } header: {
            header("محتاج مراجعة")
        }
    }

    private func reviewAnswer(_ s: HomeSnapshot) -> String {
        if s.badCount > 0 { return "\(s.badCount) خطأ" }
        if s.noteCount > 0 { return "\(s.noteCount) ملاحظة" }
        return "تمام"
    }

    private func reviewColor(_ s: HomeSnapshot) -> Color {
        if s.badCount > 0 { return Theme.red }
        if s.noteCount > 0 { return Theme.gold }
        return Theme.green
    }

    // MARK: shortcuts

    private var shortcutsSection: some View {
        Section {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                shortcut("تسجيل وجبة") { showMealForm = true }
                shortcut("تسجيل مشتريات") { showBuyForm = true }
                gridLink(.dayClose, "تقفيل اليوم", icon: "checkmark.seal", id: "home.dayclose")
                gridLink(.officers, "الضباط", icon: "person.2", id: "home.officers")
                gridLink(.accounts, "كشف الحساب", icon: "function", id: "home.accounts")
                gridLink(.collection, "تحصيل", icon: "tray.and.arrow.down", id: "home.collection")
                gridLink(.cashbook, "دفتر الخزنة", icon: "book.closed", id: "home.cashbook")
                gridLink(.suppliers, "الموردين", icon: "shippingbox.and.arrow.backward",
                         id: "home.suppliers")
                gridLink(.audit, "مراجعة الأرقام", icon: "checklist", id: "home.audit")
                gridLink(.monthClose, "قفل الشهر", icon: "lock", id: "home.monthclose")
                gridLink(.trash, "سلة المحذوفات", icon: "trash", id: "home.trash")
            }
            .listRowBackground(Theme.card)
            .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))


        } header: {
            header("اختصارات")
        }
    }

    /// One tile, one route. The grid sits in a single List row, and links sharing a row arm
    /// together: with `NavigationLink { destination }` a tap pushed the whole set, and with
    /// `NavigationLink(value:)` it still pushed the set — the row is what gets activated, and the
    /// last link in it won, so «الضباط» landed on «سلة المحذوفات». A button has no destination of
    /// its own to arm: it writes one value and the push follows that value alone.
    private func gridLink(_ kind: HomeRoute, _ title: String, icon: String, id: String) -> some View {
        Button {
            picked = kind
        } label: {
            shortcutLabel(title, icon: icon)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    /// Where each row goes. One case per row, so a row cannot land on another row's screen.
    @ViewBuilder private func route(_ kind: HomeRoute) -> some View {
        switch kind {
        case .dayClose: DailyCloseView()
        case .officers: OfficersView()
        case .accounts: AccountsView()
        case .collection: CollectionView()
        case .cashbook: CashBookView()
        case .suppliers: SuppliersView()
        case .audit: AuditView()
        case .monthClose: MonthCloseView()
        case .trash: TrashView()
        }
    }

    private func shortcutLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 13))
            Text(title).font(.system(size: 13, weight: .semibold))
            Spacer(minLength: 0)
        }
        .foregroundColor(Theme.terra)
        .padding(.vertical, 10)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .background(Theme.card2)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func shortcut(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Theme.card2)
                .foregroundColor(Theme.terra)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: period numbers

    private func periodSection(_ s: HomeSnapshot) -> some View {
        Section {
            line("قيمة المخزون", NumberText.plain(s.stockValue))
            line("وجبات الفترة", "\(s.mealsCount)، أكل \(NumberText.plain(s.mealsCost)) جنيه"
                 + (s.mealsGas > 0.005 ? " · غاز \(NumberText.plain(s.mealsGas))" : ""))
            // النثريات المستهلكة ÷ عدد الضباط. The label used to say «سعر الوجبة من النثريات»,
            // the same words النثريات uses for a different figure — المستهلكة ÷ عدد الوجبات —
            // so the same sentence carried two numbers on two screens.
            line("نصيب الضابط من النثريات", NumberText.plain(s.rate))
        } header: {
            header("أرقام الفترة")
        }
    }

    private func line(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(.system(size: 13)).foregroundColor(Theme.label)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
        .listRowBackground(Theme.card)
    }

    // MARK: footer

    private func footerSection(_ s: HomeSnapshot) -> some View {
        Section {
            if s.canUndo {
                Button {
                    undoAsk = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.uturn.backward").font(.system(size: 12))
                        Text("تراجع عن آخر عملية").font(.system(size: 13, weight: .semibold))
                        Spacer()
                        Text(s.undoLabel).font(.system(size: 11)).foregroundColor(Theme.muted)
                    }
                    .foregroundColor(Theme.terra)
                }
                .listRowBackground(Theme.card)
                .accessibilityIdentifier("home.undo")
            }

            NavigationLink {
                PriceHistoryView()
            } label: {
                Text("تاريخ الأسعار")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.terra)
            }
            .listRowBackground(Theme.card)
        }
    }

    private func header(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Theme.muted)
    }
}
