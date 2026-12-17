import SwiftUI

/// الرئيسية: where the app opens, the same way the web app opens on it. The
/// numbers come from the engines the other screens use; anything the web app has
/// that this app cannot fill in yet is listed at the bottom, not invented.
/// The shortcuts grid's rows. A value carries no activation state, so one tap cannot arm the grid.
enum HomeRoute: Hashable {
    case dayClose, officers, accounts, collection, cashbook, suppliers, audit, monthClose, trash
    case tour, monitor, priceHistory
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

    /// The meal types of today that are already written down, for the segments' gold dots.
    private var recordedTypes: Set<String> {
        Set(model.doc.meals.filter { $0.date == model.today }.map { $0.t })
    }

    /// The first meal of today that is still open. The panel names it on the amber card whether or
    /// not the segments above are looking at it: the card is about the day, not about the tab.
    private var openType: String? {
        MealEngine.types.first { !recordedTypes.contains($0) }
    }

    private var snap: HomeSnapshot {
        HomeEngine.snapshot(model.doc, today: model.today, raw: model.rawDoc)
    }

    var body: some View {
        let s = snap
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                heroSection(s)
                tourSection
                dayLine
                MealSegments(selected: $mealType, recorded: recordedTypes)
                    .kitRow()
                openMealCard
                todayCard(s)
                reviewLine(s)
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
        HeroCard {
            HeroFigure(caption: "رصيد الخزنة", value: NumberText.plain(s.cash), unit: "جنيه")
                .accessibilityIdentifier("home.cash")
            GoldRule(width: nil, height: 1)
            HeroPair(firstCaption: "متبقي على الضباط", firstValue: NumberText.plain(s.owedByOfficers),
                     secondCaption: "مستحقات للموردين", secondValue: NumberText.plain(s.supplierDebt))
        }
        .kitRow()
    }

    // MARK: tour

    /// جولة سريعة: five steps for the first week, standing at the top of الرئيسية until he has
    /// walked it or skipped it. الدليل opens it again whenever he wants.
    ///
    /// Two buttons in one row, not a `NavigationLink` and not a button around a button: the row
    /// opens the tour, the ✕ on its left puts it away for good. A link inside a List row also drew
    /// the row's own disclosure chevron at the far edge of the page, outside the white card, which
    /// is the stray chevron that used to float here.
    @ViewBuilder
    private var tourSection: some View {
        if !tourDone {
            HStack(spacing: 8) {
                Button {
                    picked = .tour
                } label: {
                    HStack(spacing: 6) {
                        Text("جولة سريعة")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Theme.label)
                        Image(systemName: "sparkles")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.gold)
                        Spacer(minLength: 0)
                        Text("خمس خطوات لأول أسبوع")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.tour")

                Button {
                    tourDone = true
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.muted)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Theme.card2))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.tour.dismiss")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.card))
            .overlay(
                RoundedRectangle(cornerRadius: 16).stroke(Theme.hairline, lineWidth: 1)
            )
            .kitRow()
        }
    }

    // MARK: the day

    /// «النهارده · الخميس ١٧ ديسمبر»: a quiet line, the way the panel writes it. It used to be a
    /// section head with a bar and the date in bold, which read as a title for the card below it.
    private var dayLine: some View {
        HStack(spacing: 0) {
            Text(HomeEngine.dayHeading(model.today))
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 0)
        }
        .kitRow()
        .accessibilityIdentifier("home.dayline")
    }

    /// The amber card that names the meal nobody has written down yet, with the one button that
    /// writes it. It sits on the page like the panel's, not inside the white card.
    @ViewBuilder
    private var openMealCard: some View {
        if let open = openType {
            MealNudge(title: "\(MealEngine.typeLabel(open)) النهاردة لسه ما اتسجلش",
                      note: "سجّله عشان يتخصم من المخزون، ويتحسب على اللي أكل",
                      button: "سجّل \(MealEngine.typeLabel(open))") {
                showMealForm = true
            }
            .kitRow()
        }
    }

    /// The meal the segments are looking at, and who is at it. One card, three bands, the same
    /// shape the panel draws: the meal and its line, then الموجودين, then the quiet attendance note.
    private func todayCard(_ s: HomeSnapshot) -> some View {
        let meal = HomeEngine.mealOfType(model.doc, today: model.today, type: mealType)
        let present = s.officerCount - awayOfficers.count
        return WhiteCard {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(MealEngine.typeLabel(mealType)) النهاردة")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(mealLine(meal))
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Hairline()

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("الموجودين")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.label)
                Spacer(minLength: 8)
                Text("\(present) من \(s.officerCount)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .environment(\.layoutDirection, .leftToRight)
            }

            Hairline()

            Text(attendanceNote)
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .kitRow()
    }

    /// What the meal says about itself: its dish and its share when it is written down, and the one
    /// sentence it owes when it is not.
    private func mealLine(_ meal: Meal?) -> String {
        guard let meal else { return "لسه ما اتسجلش" }
        let head = NumberText.plain(FinanceEngine.perHead(meal))
        let portions = NumberText.plain(FinanceEngine.portions(meal))
        return meal.name + " · " + head + " للفرد · " + portions + " آكل"
            + (meal.sub ? " · مدعومة" : "")
    }

    private var attendanceNote: String {
        let guests = expectedGuests > 0
            ? "+\(Theme.number(expectedGuests)) ضيف متوقع"
            : "مفيش ضيوف متوقعين"
        let away = awayOfficers.isEmpty ? "مفيش إجازات" : "\(awayOfficers.count) في إجازة"
        return guests + " · " + away
    }

    // MARK: review

    /// One review, one answer, on one line: the panel does not put it in a card and neither does
    /// this. There used to be two rows here, one counting the audit and one counting stock and
    /// price alerts from their own source, so the same screen said «تمام» in green and «2»
    /// underneath it. المراقبة is the review now, so this line is its only answer and it opens it.
    private func reviewLine(_ s: HomeSnapshot) -> some View {
        Button {
            picked = .monitor
        } label: {
            HStack(spacing: 6) {
                Image(systemName: reviewIcon(s))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(reviewColor(s))
                Text(reviewText(s))
                    .font(.system(size: 11.5))
                    .foregroundColor(Theme.muted)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .kitRow()
        .accessibilityIdentifier("home.monitor")
    }

    private func reviewText(_ s: HomeSnapshot) -> String {
        if s.badCount > 0 { return "\(s.badCount) خطأ في البيانات، افتح المراقبة" }
        if s.noteCount > 0 { return "\(s.noteCount) ملاحظة، افتح المراقبة" }
        return "المخزون والأسعار والبيانات تمام، مفيش حاجة محتاجة مراجعة"
    }

    private func reviewIcon(_ s: HomeSnapshot) -> String {
        if s.badCount > 0 || s.noteCount > 0 { return "exclamationmark.circle" }
        return "checkmark"
    }

    private func reviewColor(_ s: HomeSnapshot) -> Color {
        if s.badCount > 0 { return Theme.red }
        if s.noteCount > 0 { return Theme.gold }
        return Theme.green
    }

    // MARK: shortcuts

    private var shortcutsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            QuietHead(title: "اختصارات")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8),
                                GridItem(.flexible(), spacing: 8)], spacing: 8) {
                actionTile("تسجيل مشتريات", icon: "cart") { showBuyForm = true }
                actionTile("تسجيل وجبة", icon: "fork.knife") { showMealForm = true }
                routeTile(.officers, "الضباط", icon: "person.2", id: "home.officers")
                routeTile(.dayClose, "تقفيل اليوم", icon: "checkmark.seal", id: "home.dayclose")
                routeTile(.collection, "تحصيل", icon: "tray.and.arrow.down", id: "home.collection")
                routeTile(.accounts, "كشف الحساب", icon: "function", id: "home.accounts")
                routeTile(.suppliers, "الموردين", icon: "shippingbox", id: "home.suppliers")
                routeTile(.cashbook, "دفتر الخزنة", icon: "book.closed", id: "home.cashbook")
                routeTile(.audit, "مراجعة الأرقام", icon: "checklist", id: "home.audit")
                routeTile(.monthClose, "قفل الشهر", icon: "lock", id: "home.monthclose")
                routeTile(.trash, "سلة المحذوفات", icon: "trash", id: "home.trash")
            }
        }
        .kitRow()
    }

    /// A tile that writes something: filled maroon, white text, the icon in its own circle on the
    /// left, the way the panel draws the two at the top of the grid.
    private func actionTile(_ title: String, icon: String,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.onAction)
                Spacer(minLength: 0)
                TileIcon(icon: icon, tint: Theme.onAction, fill: Color.white.opacity(0.14))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(Theme.action))
        }
        .buttonStyle(.plain)
    }

    /// A tile that opens a screen: white, maroon text, the same circle. The tap writes one route
    /// rather than arming a row full of links.
    private func routeTile(_ kind: HomeRoute, _ title: String, icon: String,
                           id: String) -> some View {
        Button {
            picked = kind
        } label: {
            HStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.terra)
                Spacer(minLength: 0)
                TileIcon(icon: icon, tint: Theme.terra, fill: Theme.terra.opacity(0.08))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(Capsule().fill(Theme.card))
            .overlay(Capsule().stroke(Theme.hairline, lineWidth: 1))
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
        case .tour: TourView()
        case .monitor: MonitorView()
        case .priceHistory: PriceHistoryView()
        }
    }

    // MARK: period numbers

    private func periodSection(_ s: HomeSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            QuietHead(title: "أرقام الفترة")
            WhiteCard {
                PeriodRow(label: "قيمة المخزون", figure: NumberText.plain(s.stockValue),
                          unit: "جنيه", divider: false)
                PeriodRow(label: "وجبات الفترة", figure: "\(s.mealsCount)", unit: "وجبة",
                          note: mealsNote(s), divider: true)
                // النثريات المستهلكة ÷ عدد الضباط. The label used to say «سعر الوجبة من النثريات»,
                // the same words النثريات uses for a different figure — المستهلكة ÷ عدد الوجبات —
                // so the same sentence carried two numbers on two screens.
                PeriodRow(label: "نصيب الضابط من النثريات", figure: NumberText.plain(s.rate),
                          unit: "جنيه", divider: true)
                Button {
                    picked = .priceHistory
                } label: {
                    HStack(spacing: 6) {
                        Text("تاريخ الأسعار")
                            .font(.system(size: 14))
                            .foregroundColor(Theme.muted)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                    .padding(.top, 9)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.pricehistory")
            }
        }
        .kitRow()
    }

    private func mealsNote(_ s: HomeSnapshot) -> String {
        let food = "أكل \(NumberText.plain(s.mealsCost)) جنيه"
        if s.mealsGas > 0.005 { return food + " · غاز \(NumberText.plain(s.mealsGas)) جنيه" }
        return food
    }

    // MARK: footer

    private func footerSection(_ s: HomeSnapshot) -> some View {
        Group {
            if s.canUndo {
                WhiteCard {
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
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("home.undo")
                }
                .kitRow()
            }
        }
    }
}

// MARK: - the small pieces this screen draws

/// The day's meal types as one track with the chosen one on a white pill, and a gold dot on every
/// type nobody has written down yet. The system's segmented picker cannot carry the dot and paints
/// its own greys, so the screen draws the panel's own.
private struct MealSegments: View {
    @Binding var selected: String
    let recorded: Set<String>

    var body: some View {
        HStack(spacing: 2) {
            ForEach(MealEngine.types, id: \.self) { type in
                Button {
                    selected = type
                } label: {
                    HStack(spacing: 4) {
                        Text(MealEngine.typeLabel(type))
                            .font(.system(size: 13, weight: selected == type ? .semibold : .regular))
                            .foregroundColor(selected == type ? Theme.label : Theme.muted)
                        if !recorded.contains(type) {
                            Circle()
                                .fill(Theme.gold)
                                .frame(width: 5, height: 5)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(selected == type ? Theme.card : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.card2))
        .accessibilityIdentifier("home.segments")
    }
}

/// The amber card naming the meal nobody has written down: the icon on the right, the sentence,
/// and the one small button that writes it on the left.
private struct MealNudge: View {
    let title: String
    let note: String
    let button: String
    let action: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 15))
                .foregroundColor(Theme.gold)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                Text(note)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            Spacer(minLength: 6)
            Button(action: action) {
                Text(button)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.onAction)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Theme.action))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.registerMeal")
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.gold.opacity(0.10)))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Theme.gold.opacity(0.30), lineWidth: 1)
        )
    }
}

/// A small quiet title over a group of tiles: no bar, no tint, the way the panel writes
/// «اختصارات» and «أرقام الفترة».
private struct QuietHead: View {
    let title: String

    var body: some View {
        HStack(spacing: 0) {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 0)
        }
    }
}

/// The icon at the end of a shortcut tile, in its own soft circle.
private struct TileIcon: View {
    let icon: String
    let tint: Color
    let fill: Color

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(tint)
            .frame(width: 24, height: 24)
            .background(Circle().fill(fill))
    }
}

/// A figure in أرقام الفترة: the label on the right, the figure and its unit on the left, an
/// optional quiet line under it, and a hairline that the first row does not draw.
private struct PeriodRow: View {
    let label: String
    let figure: String
    var unit: String? = nil
    var note: String? = nil
    var divider: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            if divider {
                Hairline()
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(label)
                        .font(.system(size: 14))
                        .foregroundColor(Theme.muted)
                    if let note {
                        Text(note)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted.opacity(0.85))
                    }
                }
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(figure)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.terra)
                        .environment(\.layoutDirection, .leftToRight)
                    if let unit {
                        Text(unit)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
            .padding(.vertical, 9)
        }
    }
}

/// The hairline that closes a band inside a card.
private struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.hairline)
            .frame(height: 1)
    }
}
