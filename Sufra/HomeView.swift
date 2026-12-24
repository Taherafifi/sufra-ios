import SwiftUI
import Combine

/// الرئيسية: where the app opens, the same way the web app opens on it. The
/// numbers come from the engines the other screens use; anything the web app has
/// that this app cannot fill in yet is listed at the bottom, not invented.
/// The shortcuts grid's rows. A value carries no activation state, so one tap cannot arm the grid.
enum HomeRoute: Hashable {
    case dayClose, officers, accounts, collection, cashbook, suppliers, audit, monthClose, trash
    case tour, monitor, priceHistory
    /// علامة الحساب في الهيدر
    case account
}

struct HomeView: View {
    @EnvironmentObject var model: AppModel

    @State private var mealType = "l"

    @State private var showMealForm = false
    /// the type the meal form opens on: set by the card that names the meal, empty when the form is
    /// opened from the shortcuts grid and keeps its own default (١٥٦)
    @State private var mealFormType = ""
    @State private var showBuyForm = false
    @State private var undoAsk = false
    @State private var showChat = false
    @State private var unread = 0
    /// الساعة اللي الهيدر بيقرا منها. `Date()` جوه body بتتحسب وقت الرسم بس، فالتطبيق اللي
    /// فاضل مفتوح عبر نص الليل كان بيفضل شايل تاريخ أمس لحد ما حاجة تخلّيه يرسم تاني — وده اللي
    /// خلّى الهيدر يقول ٢٣ و«تقفيل اليوم» يفتح على ٢٤. الدقيقة اللي بتمشي بترسم من جديد.
    @State private var now = Date()
    /// the tour is offered on الرئيسية until he finishes it or skips it
    @AppStorage(TourEngine.storeKey) private var tourDone = false

    /// HomeView's own stack, the same shape المزيد uses (MoreView.swift:39-48): a tile appends one
    /// route and the stack pushes exactly that one.
    ///
    /// It used to be `picked: HomeRoute?` with `.navigationDestination(isPresented:)`, which read
    /// `picked` from the body captured before the tap. Run #40 tapped «تقفيل اليوم» and no screen
    /// opened at all — two tests waited on `day.root` and never saw it, and MoreView.swift:13-19
    /// records the same fault from when المزيد had it (the screen that opened was one tap behind).
    @State private var path: [HomeRoute] = []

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
        NavigationStack(path: $path) {
            content(snap)
        }
        // أي دوسة على بلاطة بترمي شاشة = تنقل: بانر الخطأ بيخص الشاشة اللي كتبته (E1)
        .onChange(of: path) { _ in model.error = nil }
    }

    /// Everything الرئيسية draws, inside the stack the shortcut tiles push onto.
    private func content(_ s: HomeSnapshot) -> some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                headerSection(s)
                heroSection(s)
                // «تقفيل اليوم» هنا مش في الشبكة: مكانه بيعتمد على كارت الخزنة بس، مش على طول
                // المحتوى اللي تحته. في الشبكة كان بيتحدد بكل اللي فوقه (بند ٣٦٤).
                dayCloseAction
                tourSection
                // سطر تاريخ الصفحة تحت «جولة سريعة» زي الصورة: نفس تاريخ الهيدر بالظبط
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
            .navigationDestination(for: HomeRoute.self) { route($0) }
        }
        // الصورة المعتمدة مفيهاش عنوان فوق الهيدر: شريط التنقل مخفي في الرئيسية بس.
        // الشاشات اللي بتتفتح منها بتحتفظ بشريطها وعنوانها وزرار الرجوع.
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showChat) {
            ChatView()
        }
        .task { unread = await model.chatUnreadCount() }
        // دقيقة بدقيقة: التاريخ والتحية بيتابعوا ساعة التليفون، ولو عدّى نص الليل وهما مفتوحين
        // بيتغيّروا معاه. ونفس الدوسة بتراجع يوم الدفتر عشان «تقفيل اليوم» يبقى على نفس اليوم.
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { tick in
            now = tick
            if BooksTime.today() != model.today { model.refreshToday() }
        }
        // الشات بيتفتح كـsheet والرئيسية ما بتختفيش، فـtask مش بتتكرر: من غير السطر ده العدّاد بيفضل
        // على رقمه القديم بعد ما الشات يتقري، والبادج ما بيتصفّرش.
        .onChange(of: showChat) { open in
            if !open { Task { unread = await model.chatUnreadCount() } }
        }
        .onAppear { mealType = HomeEngine.nextMealType(model.doc, today: model.today) }
        .sheet(isPresented: $showMealForm) {
            MealFormView(type: mealFormType).environmentObject(model)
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

    // MARK: header

    /// هيدر الرئيسية زي الصورة اللي طاهر باعتها: أفاتار بإطار دهبي على اليمين، تحية عريضة
    /// وأيقونة هلال/شمس على يمينها، اسم الضابط سطر لوحده، التاريخ وأيقونة تقويم على شماله،
    /// وعلى أقصى الشمال فقاعة شات بعدّاد رقمي وجرس بنقطة حمرا.
    ///
    /// عرض بس: مابيقراش ولا بيحسب ولا بيرسم أي رقم فلوس. الشات بعدّاد الرسائل اللي ما اتقريتش،
    /// والجرس بنقطة لما يبقى في ملاحظات محتاجة مراجعة (نفس رقم سطر المراجعة).
    ///
    /// الصورة: التطبيق مابيخزّنش صورة مستخدم (مفيش حقل صورة في العضو ولا في الجلسة)، ومفيش أصل
    /// صورة شخص في المشروع — فالمكان ده شايل أيقونة الحساب من النظام (person.fill) جوه الإطار
    /// الدهبي، ومكانها جاهز لأول صورة ثابتة تتحط في الأصول.
    private func headerSection(_ s: HomeSnapshot) -> some View {
        HStack(spacing: 10) {
            Button {
                path.append(.account)
            } label: {
                ZStack {
                    Circle().fill(Theme.card).frame(width: 44, height: 44)
                    Image(systemName: "person.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(Theme.muted)
                }
                .overlay(Circle().stroke(Theme.gold, lineWidth: 2))
                .contentShape(Circle())
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier("home.profile")

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    // الأيقونة على يمين النص: أول عنصر في HStack في واجهة RTL هو الأيمن
                    Image(systemName: HomeGreeting.symbol(hour: currentHour))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(isMorning ? Theme.gold : Theme.terra)
                        .accessibilityIdentifier("home.mood")
                    Text(greetingLine)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Theme.label)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .accessibilityIdentifier("home.greeting")
                }
                Text(nameLine)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityIdentifier("home.name")
                HStack(spacing: 4) {
                    // التاريخ بيوم الدفتر (القاهرة)، زي شاشة التقفيل — والتقويم على شماله
                    Text(HomeEngine.dayLabel(HomeGreeting.bookKey(now)))
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)
                        .accessibilityIdentifier("home.date")
                    Image(systemName: "calendar")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.muted)
                        .accessibilityIdentifier("home.dateicon")
                }
            }
            Spacer(minLength: 0)

            // الترتيب زي ما طاهر اختاره: الجرس على الشمال، والشات بعده.
            // الشات بعدّاد رقمي
            mark("bubble.left.and.bubble.right", count: unread, id: "home.chat", numbered: true,
                 badge: .topTrailing) {
                showChat = true
            }
            // الجرس بنقطة حمرا على يمينه، وبيفتح المراقبة (اللي سطر المراجعة بيقول عليه)
            mark("bell", count: s.noteCount, id: "home.notifications", numbered: false,
                 badge: .topLeading) {
                path.append(.monitor)
            }
        }
        .kitRow()
    }

    /// علامة في الهيدر: دايرة فاتحة بحدود رفيعة. `numbered` بتخلّي العدّاد رقم، وغير كده نقطة حمرا.
    /// `badge` هو ركن العلامة اللي العدّاد يقعد فيه — في واجهة RTL الـleading هو اليمين.
    private func mark(_ symbol: String, count: Int, id: String, numbered: Bool,
                      badge: Alignment, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack(alignment: badge) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Theme.terra)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.card))
                    .overlay(Circle().stroke(Theme.hairline, lineWidth: 1))
                if count > 0 {
                    if numbered {
                        Text("\(min(count, 99))")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4).padding(.vertical, 1)
                            .background(Theme.red)
                            .clipShape(Capsule())
                            .offset(x: 4, y: -3)
                    } else {
                        Circle().fill(Theme.red)
                            .frame(width: 8, height: 8)
                            .offset(x: 1, y: -1)
                    }
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier(id)
    }

    /// سطر تاريخ الصفحة: «النهاردة · الأربعاء 23 ديسمبر» تحت «جولة سريعة»، من ساعة التليفون
    /// زي الهيدر — عشان السطرين ما يقولوش تاريخين مختلفين.
    private var dayLine: some View {
        HStack {
            Spacer(minLength: 0)
            Text(HomeEngine.dayHeading(HomeGreeting.bookKey(now)))
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .accessibilityIdentifier("home.dayline")
        }
        .kitRow()
    }

    /// التحية من ساعة التليفون دلوقتي، مش من ساعة السيرفر.
    private var greetingLine: String {
        HomeGreeting.greeting(hour: currentHour)
    }

    /// اسم الضابط المسجّل، سطر لوحده تحت التحية.
    private var nameLine: String {
        let name = (model.member?.displayName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "—" : name
    }

    private var currentHour: Int {
        Calendar.current.component(.hour, from: now)
    }

    private var isMorning: Bool {
        HomeGreeting.morningHours.contains(currentHour)
    }

    // MARK: hero

    private func heroSection(_ s: HomeSnapshot) -> some View {
        HeroCard {
            HeroFigure(caption: "رصيد الخزنة", value: NumberText.plain(s.cash), unit: "جنيه")
                .accessibilityElement(children: .combine)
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
                    path.append(.tour)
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

    /// The amber card that names the meal nobody has written down yet, with the one button that
    /// writes it. It sits on the page like the panel's, not inside the white card.
    @ViewBuilder
    private var openMealCard: some View {
        // the card's words and the form's type come from the same target, so the button cannot say
        // «سجّل فطار» and open a form set to غداء (١٥٦)
        if let target = MealNudgeTarget.target(open: openType) {
            MealNudge(title: target.title,
                      note: "سجّله عشان يتخصم من المخزون، ويتحسب على اللي أكل",
                      button: target.button,
                      buttonID: "home.registerMeal") {
                mealFormType = target.type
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
            // The meal's own band only when there is a meal. A meal nobody has written down is
            // already named on the amber card above, with the button that writes it; repeating
            // «لسه ما اتسجلش» here made the screen say the same sentence twice, one under the other.
            if meal != nil {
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
            }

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
            path.append(.monitor)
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
            // Two tiles per row, as plain rows. A LazyVGrid inside one List row only hit-tests the
            // part it laid out last, so a tile sitting below the fold swallowed the tap until the
            // list was scrolled: «تقفيل اليوم» was at y=707.5 and did nothing, and after one swipe it
            // moved to y=207.8 and opened (٢٦٢). Eleven tiles gain nothing from being lazy.
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    actionTile("تسجيل مشتريات", icon: "cart") { showBuyForm = true }
                    actionTile("تسجيل وجبة", icon: "fork.knife") { showMealForm = true }
                }
                HStack(spacing: 8) {
                    routeTile(.officers, "الضباط", icon: "person.2", id: "home.officers")
                    // «تقفيل اليوم» طلع من الشبكة لصف تحت كارت الخزنة (dayCloseAction): مكانه في
                    // الشبكة كان بيتحدد بطول المحتوى فوقه، وعلى ٣٩٠ دخل جوّه الشريط (#389).
                    Color.clear.frame(maxWidth: .infinity)
                }
                HStack(spacing: 8) {
                    routeTile(.collection, "تحصيل", icon: "tray.and.arrow.down", id: "home.collection")
                    routeTile(.accounts, "كشف الحساب", icon: "function", id: "home.accounts")
                }
                HStack(spacing: 8) {
                    routeTile(.suppliers, "الموردين", icon: "shippingbox", id: "home.suppliers")
                    routeTile(.cashbook, "دفتر الخزنة", icon: "book.closed", id: "home.cashbook")
                }
                HStack(spacing: 8) {
                    routeTile(.audit, "مراجعة الأرقام", icon: "checklist", id: "home.audit")
                    routeTile(.monthClose, "قفل الشهر", icon: "lock", id: "home.monthclose")
                }
                HStack(spacing: 8) {
                    routeTile(.trash, "سلة المحذوفات", icon: "trash", id: "home.trash")
                    // keeps the last tile at half width, where the grid put it
                    Color.clear.frame(maxWidth: .infinity)
                }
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
            // the whole capsule takes the tap, not just the words in it: run #53 measured a tap on
            // the tile's label line opening nothing while a tap 16 points higher opened the screen
            .contentShape(Capsule())
        }
        // نفس سبب المربعات التانية: صف واحد، أكتر من زرار، borderless
        .buttonStyle(.borderless)
    }

    /// A tile that opens a screen: white, maroon text, the same circle. The tap writes one route
    /// rather than arming a row full of links.
    private func routeTile(_ kind: HomeRoute, _ title: String, icon: String,
                           id: String) -> some View {
        Button {
            path.append(kind)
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
            .contentShape(Capsule())
        }
        // borderless مش plain: صف واحد فيه أكتر من زرار plain بيخلي الصف نفسه ياخد اللمسة،
        // فالزرار يبان hittable ومابيعملش حاجة (٢٥٩/٢٦٢)
        .buttonStyle(.borderless)
        .accessibilityIdentifier(id)
    }

    /// «تقفيل اليوم»: إجراء بعرض الصفحة تحت كارت الخزنة مباشرة، مش مربع في الشبكة.
    ///
    /// بند ٣٦٤: في الشبكة كان مكانه بيتحدد بطول كل اللي فوقه، واللي بيتغيّر مع عرض الشاشة.
    /// قياس الرانين: على ٣٩٣×٨٥٢ (#370) التايل كان maxY ٧٤٩ والشريط بيبدأ ٧٥٢.٦٧ — فوقه بـ٣.٦٧ بس؛
    /// وعلى ٣٩٠×٨٤٤ (#389) المحتوى فوقه كبر ٤٠.٣٣ نقطة (سطرين لفّوا)، فالـnotch رجّع ١٢ بس،
    /// والتايل بقى maxY ٧٧٧.٣٣ جوّه الشريط بـ٣٢.٦٧.
    ///
    /// مكانه هنا بيعتمد على كارت الخزنة لوحده (ارتفاعه ثابت: الأرقام `lineLimit(1)` والكابشنات
    /// سطر واحد)، مش على طول اللي تحته. فأي سطر يتضاف في الصفحة مابيحركوش، والشبكة بقت ٨ مربعات
    /// متساوية من غير خلية ناقصة.
    private var dayCloseAction: some View {
        routeTile(.dayClose, "تقفيل اليوم", icon: "checkmark.seal", id: "home.dayclose")
            .kitRow()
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
        // The list itself, not the sheet's wrapper: `PriceHistoryView` brings its own
        // `NavigationStack` for the sheet, and a push that carries a second stack loses the back
        // button. `PriceHistoryList` is the screen; the wrapper is only for showing it in a sheet.
        case .priceHistory: PriceHistoryList()
        case .account: AccountView()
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
                    path.append(.priceHistory)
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

