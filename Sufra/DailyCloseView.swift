import SwiftUI
import UIKit

/// تقفيل اليوم: today's cash movement, the drawer total, the balance and the closed
/// days. Pushed from الرئيسية, which carries the day close as its own screen.
/// Same numbers as the web app's vday()/ledgerRows()/cash().
///
/// The page is the panel's page: a quiet date, the amber card for the meal still open, the maroon
/// drawer card, one balance card holding الأصول and المصادر under a green all-clear, one card per
/// movement, then التقفيل as a card with the button outside it.
struct DailyCloseView: View {
    @EnvironmentObject var model: AppModel

    private var lines: DayLines { model.todayLines }

    @State private var countText = ""
    /// بلوك العجز بيبدأ مختصر (السطر + الزرارين). صفوف الضباط بتظهر بعد ما يدوس واحد من الزرارين:
    /// البلوك الكامل بيطول ~٢١٠ نقطة وبيزق كارت «عدّ الخزنة» تحت الكيبورد (ران #459 — السطر بان
    /// والخانة اختفت). المختصر ~٩٠ نقطة، فالخانة تفضل ظاهرة تحته.
    @State private var allocationStarted = false
    /// الكيبورد بيتقفل بالزرار اللي فوقه أو بأي توزيع. `.scrollDismissesKeyboard` لوحدها ماقفلتهوش
    /// في ران ٢٥٤: الزر «اقفل اليوم» فضل تحت لوحة الأرقام و`hittable=false` بعد ٨ سحبات.
    @FocusState private var countFocused: Bool
    /// الكيبورد مفتوح فعلًا، مش الخانة متركّز عليها: خانة التوزيع كمان بتفتح لوحة أرقام.
    @State private var keyboardUp = false
    /// الشريط العايم بيتشال وهو مفتوح: بيقف فوق الكيبورد ويغطي نص كارت «التقفيل».
    @Environment(\.tabBarHidden) private var tabBarHidden
    @State private var allocation: [String: String] = [:]
    @State private var showMealForm = false

    /// The meal types of today already written down, and the first one that is not.
    private var recordedTypes: Set<String> {
        Set(model.doc.meals.filter { $0.date == model.today }.map { $0.t })
    }

    private var openType: String? {
        MealEngine.types.first { !recordedTypes.contains($0) }
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            // **تايل التقفيل ثابت فوق الكيبورد، مش صف في القايمة.** كل مطاردة لمقاس لوحدها
            // (`scrollTo` بـ.center وبـ.bottom) وقعت على مقاس تاني: #480 على ٣٩٣، #487 على ١٨،
            // وكودماجيك على iOS 27. الحل الجذري: الكارت والزرار **بره** القايمة في
            // `.safeAreaInset(edge: .bottom)` — بيقعد فوق الكيبورد تلقائيًا ويرجع تحت لما يقفل،
            // من غير أي توقيت ولا ارتفاع محسوب. القايمة بتتمرّر لوحدها تحته.
            List {
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: DailyCloseView
                if let err = model.error {
                KitSection {
                Text(err)
                .font(.system(size: 13))
                .foregroundColor(Theme.red)
                }
                }
                dayLine
                openMealCard
                cashHero
                balanceSection
                movementsSection
                closedSection
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            // **مفيش حجز شريط على القايمة خلاص.** التايل بقى `safeAreaInset`، فهو اللي بيحجز
            // مساحته بنفسه (والـ٧٢ بتاع الشريط العايم بقوا padding تحته جوّه الـinset). الحجز
            // القديم كان بيقصّ ٧٢ نقطة من ارتفاع القايمة زيادة عن اللزوم، فآخر صفوف «تفاصيل
            // الميزان» وكارت «فطار النهاردة» كانوا بيبانوا مقصوصين فوق التايل — والقايمة كانت
            // بتسيب مساحة حجز فاضية تحت آخر كارت (لقطة ١٨ و٠٤ من Revyl على ٣٩٣).
            // ٦٤ نقط حجز تحت القايمة والكيبورد مفتوح اتشالوا: الحجز بيقصّ من الشاشة بقدره
            // ومابيسحبش المحتوى، فسطر «عجز … جنيه» اللي كان بيبان على ٣٩٠ في ران #448 اختفى
            // خالص في ران #453. المساحة بتتساب للقايمة، والسحب اللي بيوقّف الكارت في مكانه
            // بيحصل في التيست قبل التركيز (SufraShotsTests ٠٤ و DayCloseHitTests.test03).
            // .interactively keeps the keyboard until the drag is long enough, and the count field
            // sits right above «اقفل اليوم»: the button stayed under the number pad and the close
            // could not be tapped at all (run 50481642843, testItem03). Any scroll now puts it away.
            .scrollDismissesKeyboard(.never)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            // اليوم بيتحسب من جديد أول ما الشاشة تفتح: سطر «بتقفل يوم» بيتّرسم من `model.today`،
            // و`closeDay` بيحدّثه في لحظة الضغط — فمن غير السطر ده السطر يقدر يقول ٢٤ والكتابة
            // تقفل ٢٥ (تطبيق مفتوح عبر نص الليل، أو أول دقيقة في الديمو).
            .task { model.refreshToday() }
            .onReceive(NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillShowNotification)) { _ in
                keyboardUp = true
            }
            .onReceive(NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardUp = false
            }
            // الشريط العايم بيتشال وهو مفتوح: مكانه فوق الكيبورد بالظبط فوق كارت «التقفيل»،
            // فسطر «عجز … جنيه» وزرار «وزّع بالتساوي» كانوا تحته (ران #442).
            .onChange(of: keyboardUp) { up in
                tabBarHidden.wrappedValue = up
            }
            // عدّ جديد = بلوك جديد: الصفوف ترجع مستخبية والبلوك يرجع مختصر.
            .onChange(of: countText) { _ in allocationStarted = false }
            // الشاشة بتتقفل والكيبورد مفتوح: الشريط بيرجع مع أول شاشة بعدها.
            .onDisappear { tabBarHidden.wrappedValue = false }
            .accessibilityIdentifier("day.root")
            // التايل نفسه: بيتثبت فوق الكيبورد لأنه inset على حافة القايمة، مش صف جوّاها.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // ١١٤ وهي مقفول: نفس قاعدة الـ١٤٠ اللي `reveal` بيفرضها، والـ٧٢ بتاع الشريط
                // العايم جواها (كانت ٧٢ فحطت «اقفل اليوم» على خلوص ١٠٦ — ران #508).
                // ٢٤ والكيبورد مفتوح (كانت ٢٨). الحساب من #528: آخر محتوى في التايل عند ٤٦٠،
                // و«تم» عند ٤٩٤، فالفراغ بينهم ٣٤ نقطة — الـ٢٨ كان بيسيب ٦ نقاط فوق «تم»،
                // والـ٢٤ بيسيب ١٠. الأربعة اللي اتشالوا بيروحوا لنافذة القايمة، مش لفراغ ميت
                // (مكانش فيه فراغ ميت أصلًا: ٤٦٠ + ٢٨ = ٤٨٨ مقابل «تم» ٤٩٤).
            closeFooter.padding(.bottom, keyboardUp ? 24 : Layout.footerBand)
            }
        }
        .navigationTitle("تقفيل اليوم")
        .navigationBarTitleDisplayMode(.inline)
        // مخرج من لوحة الأرقام: الـdecimalPad مالهاش زرار رجوع، والخانة تحت «اقفل اليوم» مباشرة،
        // فمن غير الزرار ده اللي بيكتب العدّ مايقدرش يوصل للتقفيل غير بسحبة — وده اللي وقع في
        // ران ٢٥٤. «تم» بيقفل الكيبورد ويسيب اللي اتكتب زي ما هو.
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("تم") { countFocused = false }
                    .accessibilityIdentifier("day.countDone")
            }
        }
        .sheet(isPresented: $showMealForm) {
            MealFormView().environmentObject(model)
        }
    }

    // MARK: the day and the meal still open

    /// «الخميس ١٧ ديسمبر»: the panel puts it under the title, quiet. It used to be the raw ISO date
    /// inside the first card, which read as a key rather than a day.
    private var dayLine: some View {
        HStack(spacing: 0) {
            // السطر بيقول بوضوح هو بيقفل أنهي يوم: «بتقفل يوم الأربعاء ٢٤ ديسمبر». يوم الدفتر
            // بيتحدّث مع ساعة التليفون، ولو اختلف عن تاريخ الهيدر (ساعة الجهاز في منطقة تانية)
            // الكلام هنا هو اللي بيحسم اليوم اللي بيتقفل.
            Text(model.today.isEmpty ? "بتقفل يوم اليوم"
                                     : "بتقفل يوم " + HomeEngine.dayLabel(model.today))
                .font(.system(size: 12))
                .foregroundColor(Theme.muted)
            Spacer(minLength: 0)
        }
        .kitRow()
    }

    @ViewBuilder
    private var openMealCard: some View {
        if let open = openType {
            MealNudge(title: "\(MealEngine.typeLabel(open)) النهاردة لسه ما اتسجلش",
                      note: "سجّله قبل ما تقفل، عشان مفيش حاجة تفوت",
                      button: "سجّل \(MealEngine.typeLabel(open))",
                      buttonID: "day.registerMeal") {
                // the form writes the meal; the day is closed from this screen afterwards
                showMealForm = true
            }
            // معرّف الكارت نفسه: التست بيقيس إطاره عشان يثبت إنه كامل أو برّه الشاشة، مش مغطّي بالتليل.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("day.mealCard")
            .kitRow()
        }
    }

    // MARK: the drawer

    /// The maroon card: what is in the drawer now, and the day's two sides under it.
    private var cashHero: some View {
        HeroCard {
            HeroFigure(caption: "الكاش في الخزنة دلوقتي", value: Theme.number(model.drawerCash),
                       unit: "جنيه")
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("day.cash")
            GoldRule(width: nil, height: 1)
            HeroPair(firstCaption: "دخل النهاردة", firstValue: inValue,
                     secondCaption: "الخرج", secondValue: outValue,
                     firstTint: lines.inn > 0 ? Theme.green : Theme.onPanel,
                     secondTint: Theme.onPanel)
        }
        .kitRow()
    }

    private var inValue: String {
        lines.inn > 0 ? "+" + Theme.number(lines.inn) : "مفيش دخل النهاردة"
    }

    private var outValue: String {
        lines.out > 0 ? "−" + Theme.number(lines.out) : "مفيش خرج النهاردة"
    }

    // MARK: the balance

    /// الأصول والمصادر in one card, the way the panel draws it: the all-clear at the top with its
    /// green tick, the two lists under it, and each list closing on a tan band.
    private var balanceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            QuietHead(title: "الميزان")
            WhiteCard {
                balanceHead
                Hairline()
                Text("تفاصيل الميزان")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.label)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("الأصول")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(Array(model.balance.assets.enumerated()), id: \.offset) { _, line in
                    balanceRow(line)
                }
                AmountRow(label: "إجمالي الأصول", figure: Theme.number(model.balance.assetsTotal),
                          unit: "جنيه", total: true)

                Text("المصادر")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 4)
                ForEach(Array(model.balance.sources.enumerated()), id: \.offset) { _, line in
                    balanceRow(line)
                }
                AmountRow(label: "إجمالي المصادر", figure: Theme.number(model.balance.sourcesTotal),
                          unit: "جنيه", total: true)
                    // **آخر صف في تفاصيل الميزان** — ده اللي بيتقاس في مصفوفة القصّ (#kuofqx بند ٧):
                    // حاوية الميزان كلها إطارها بيعدّي الحافة شرعيًا، والصف هو اللي بيبان مقصوص
                    // أو كامل. المعرّف على الصف نفسه مش على القسم.
                    .accessibilityIdentifier("day.balanceLast")
            }
        }
        .kitRow()
        // **حد قسم الميزان، ومكان القياس الصح.** الحاوية (`day.balance`) بتاخد معرّفها هنا عشان
        // تفضل في خريطة القياس كدليل — **وهي مش اللي بيتقاس**: إطارها بيعدّي حافة التايل شرعيًا
        // (نصّها ظاهر ونصّها تحت الطيّة، وقياسها بيدي أحمر كاذب). اللي بيتقاس هو آخر صف جواها،
        // `day.balanceLast`، وهو اللي بيبان مقصوص أو كامل.
        //
        // **الحافة المتوقعة والخلوص (أرقام متوقعة من الحساب، مش قياس ران):**
        // - الكيبورد مقفول: حافة التايل ≈ ٣٣٦٫٧ نقطة، وآخر صف ميزان ≈ ٣١٩٫٧ → خلوص ≈ ١٧ نقطة
        //   (مقيس فعلًا في #528: `footerTop=336.666…` و`balanceLastMaxY=319.666…`).
        // - الكيبورد مفتوح بعد تقصير التايل: حافة التايل المتوقعة **٢٣٧٫٣–٢٤٣٫٣** نقطة (كانت
        //   ١٨٩ في #528)، مقابل شرط **٢٢٢٫٥** (آخر كارت فطار ٢١٤٫٥ + هامش ٨)، فالخلوص المتوقع
        //   **١٤٫٨–٢٠٫٨** نقطة. **الحكم على `footerTop` المقيس مقابل ٢٢٢٫٥، مش على حسابي.**
        //
        // **على الـVStack نفسه، مش على `balanceHead`.** في `a6a9c98` كان الاتنين
        // (`.accessibilityElement(children: .contain)` و`day.balance`) متعلّقين بعد `if/else`
        // جوه `@ViewBuilder` — وده مش سويفت أصلًا: «instance member 'accessibilityElement'
        // cannot be used on type 'View'». الكوميت ده ما اتبناش قبل كده (الرانين اللي عليه اتلغوا)،
        // فران #514 كان أول بناء ووقع على السطر ده.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("day.balance")
    }

    /// The green line at the top of the balance card, or the red one that says what is off.
    @ViewBuilder
    private var balanceHead: some View {
        if abs(model.balance.gap) < 0.5 {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 26, height: 26)
                    .background(Circle().fill(Theme.green))
                VStack(alignment: .leading, spacing: 3) {
                    Text("الأصول والمصادر متساويين")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.green)
                    Text(balanceLine)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .accessibilityIdentifier("day.balanced")
        } else {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundColor(Theme.red)
                VStack(alignment: .leading, spacing: 3) {
                    Text("فرق \(Theme.number(abs(model.balance.gap))) جنيه")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.red)
                    Text("الفرق بين اللي في الإيد واللي المفروض يكون — بيظهر لما العهد أو الهالك مش مسجلين كاملين")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer(minLength: 0)
            }
            .accessibilityIdentifier("day.gap")
        }
    }

    private var balanceLine: String {
        let assets = Theme.number(model.balance.assetsTotal)
        let sources = Theme.number(model.balance.sourcesTotal)
        return "\(assets) جنيه أصول · \(sources) جنيه مصادر · مفيش فرق"
    }

    private func balanceRow(_ line: BalanceLine) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(line.label)
                .font(.system(size: 13))
                .foregroundColor(Theme.label)
            Spacer(minLength: 8)
            Text(Theme.number(line.value))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(line.value < 0 ? Theme.red : Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 3)
    }

    // MARK: the day's movement

    /// One white card per movement, as the panel draws it, with the day's net in the head. The net
    /// is the one figure the panel leaves out; it is the app's own and the tests read it here.
    private var movementsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            QuietHead(title: "حركة اليوم من دفتر الخزنة", trailing: netText, trailingID: "day.net")
            if lines.rows.isEmpty {
                EmptyState(line: "مفيش حركة على الخزنة النهارده.")
            } else {
                ForEach(Array(lines.rows.suffix(12).reversed().enumerated()), id: \.offset) { _, r in
                    WhiteCard {
                        DayMovementRow(title: r.t, time: timeText(r.at),
                                       inflow: r.i, outflow: r.o)
                    }                }
            }
        }
        .kitRow()
    }

    private var netText: String {
        let sign = lines.net < 0 ? "−" : "+"
        return "الصافي " + sign + Theme.number(abs(lines.net))
    }

    /// الجملة اللي تحت خانة العدّ. محفوظة هنا كنص واحد عشان تست يقدر يقراها: «هينب بان»
    /// كانت مطبوعة على شاشة تقفيل اليوم ومحدش شافها، لأن النص كان جوه الـbody.
    static let countHint = "لو مش متأكد: الفرق بين العدّ والدفتر هيبان هنا قبل التقفيل. سيبها فاضية لو مش عايز تعدّ."

    // MARK: closing

    /// التقفيل: the card holds the count field and its note, and the button that closes the day
    /// sits outside it, full width, where the number pad cannot cover it.
    /// تايل التقفيل: كل اللي لازم يبان مع الكيبورد مفتوح — سطر العجز والزرارين، الكارت
    /// (الخانة وسطر الملاحظة)، وزرار «حدّث تقفيل اليوم». بره القايمة، ملزوق في حافة الشاشة
    /// السفلية بـ`safeAreaInset`، فمستحيل يقع تحت الكيبورد على أي مقاس.
    private var closeFooter: some View {
        VStack(alignment: .leading, spacing: keyboardUp ? 4 : 10) {
            // **عنوان «التقفيل» بيتشال والكيبورد مفتوح.** الشاشة نفسها عنوانها «تقفيل اليوم» فوق،
            // والعنوان ده بياكل ~١٧ نقطة + ١٠ مسافة من تايل هو أصل المشكلة: الكيبورد مفتوح
            // التايل ٣٠٠ نقطة (٢٧١ + ٢٨) والكيبورد و«تم» بياخدوا ٢٩١+، فالنافذة اللي القايمة
            // بتتحرك فيها ٨٨ نقطة بس (١٠١→١٨٩ في #528) — وكارت الفطار (٥٧ نقطة، بيبدأ ١٥٧٫٥)
            // كان بيدخل ٢٥٫٥ نقطة تحت حافة التايل.
            //
            // **الحافة المتوقعة والخلوص** مكتوبين عند قسم الميزان فوق (`day.balance`):
            // ٢٣٧٫٣–٢٤٣٫٣ مقابل شرط ٢٢٢٫٥، وخلوص ١٤٫٨–٢٠٫٨. الران هو اللي يحسم الرقم النهائي،
            // والحكم على `footerTop` المقيس.
            if !keyboardUp {
                QuietHead(title: "التقفيل")
            }
            // **البلوك فوق الخانة، والكارت يتقصّر وهو بيكتب.** الهندسة اللي حكمت الترتيب ده:
            // والخانة متفوّسة، النظام بيثبّتها فوق الكيبورد مباشرةً — فأي حاجة **تحتها** بتقع في
            // الشريط بين «تم» (٤٩٤) والكيبورد (٥٥٣). ده اللي وقّع #463: البلوك تحت الخانة والسطر
            // على ٥٠٧–٥٢١. والبلوك فوق من غير تقصير الكارت زقّ الخانة على الحرف (#462).
            // فالاتنين مع بعض: البلوك فوق (بعيد خالص)، وعنوان الكارت ووصفه بيتطووا وهو بيكتب.
            //
            // **حدود الشاشة:** الترتيب ده مفترض شاشة طويلة (٨٤٤ نقطة على iPhone 16e، ٨٥٢ على
            // iPhone 16). على جهاز ٤٫٧ بوصة (٦٦٧ نقطة) الكارت هيرجع تحت الكيبورد — والحل وقتها
            // تقصير الكارت أكتر، مش إعادة البلوك تحته.
            if needsAllocation { allocationBlock }
            WhiteCard {
                // **الكيبورد مفتوح = التايل بيتقصّر**: العنوان والوصف بيتطووا، وسطر الملاحظة
                // بيتشال. التايل كان ٣٢٩ نقطة والكيبورد ٢٩١ من ٨٤٤ (قياس #523)، فالمساحة فوقه
                // كانت ~٦٥ نقطة — كارت الفطار وسطر الميزان مستحيل يظهروا كاملين. التقصير بيدي
                // ~٧٨ نقطة، والشرط ما اتغيّرش ولا حرف.
                CountCardHead(collapsed: countFocused || keyboardUp,
                              hint: "اكتب المبلغ اللي عدّيته، والفرق هيتحسب لوحده — المتوقع \(Theme.number(model.drawerCash)) جنيه")
                countField
                if !keyboardUp {
                    InsetNote(text: DailyCloseView.countHint)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("day.countHint")
                }
                if let rec = model.todayRecord {
                    Text(closedSummary(rec))
                        .font(.system(size: 11))
                        .foregroundColor(abs(rec.dg ?? 0) >= 0.5 ? Theme.red : Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("day.closedSummary")
                }
            }
            Button {
                Task { await submitClose() }
            } label: {
                HStack(spacing: 8) {
                    if model.closing { ProgressView().tint(Theme.onAction) }
                    Text(model.todayRecord == nil ? "اقفل اليوم" : "حدّث تقفيل اليوم")
                        .font(.system(size: 16, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                // والكيبورد مفتوح ١٠ بدل ١٤: ٨ نقاط زيادة لنافذة القايمة.
                .padding(.vertical, keyboardUp ? 10 : 14)
                .background(canClose ? Theme.action : Theme.action.opacity(0.4))
                .foregroundColor(Theme.onAction)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canClose || model.closing)
            .accessibilityIdentifier("day.close")
        }
        .padding(.horizontal, 14)
        // **٦ / ١٢.** الـ١٢ مسافة أمان بين آخر صف في القايمة والتايل والكيبورد مقفول، فآخر صف
        // بيتقفل كامل قبل التايل بدل ما يلزق في حافته. والكيبورد مفتوح بتبقى ٦ (كانت صفر في
        // `773a63d`): نص المسافة الأمان اللي بتفرق، والباقي بيروح لنافذة القايمة.
        .padding(.top, keyboardUp ? 6 : 12)
        .padding(.bottom, 8)
        .background(Theme.bg)
        // حد التايل نفسه: التست بيقيس عليه «مفيش عنصر بيعدّي الحد».
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("day.footer")
    }

    private var countField: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    // الرقم بيتكتب بإيدينا: خانة SwiftUI بترجّع `value` في شجرة الوصول وبترسم
                    // **صفر حبر**. القياس بالبكسل: #463 = 295 بكسل غامق (المؤشر بس) و#472 = 350
                    // من 50400 في مستطيل ٨٤٠×٥٩ بكسل. الخانة فضلت للكتابة والتركيز والمؤشر،
                    // ونصّها مخفي — فلو النظام رسمه يومًا ما يفضل نسخة واحدة بس.
                    Text(countText.isEmpty ? "المبلغ المعدود" : countText)
                        .font(.system(size: 15))
                        .foregroundColor(countText.isEmpty ? Theme.muted : Theme.label)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    TextField("", text: $countText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 15))
                        .foregroundStyle(.clear)
                        // المؤشر بيقف عند آخر حرف من نص الخانة نفسها، والخانة نصّها مخفي. من غير
                        // السطرين دول المؤشر بيقف على **شمال** الخانة والرقم المرسوم على يمينها
                        // (ران #480: مؤشر على ٧٠ والرقم على ٣٥٠). LTR + trailing بيخلّي نهاية نص
                        // الخانة على اليمين، يعني المؤشر جنب آخر رقم.
                        .environment(\.layoutDirection, .leftToRight)
                        .multilineTextAlignment(.trailing)
                        .focused($countFocused)
                        .accessibilityIdentifier("day.count")
                }
                // في RTL الـleading هو الحد الأيمن: الرقم والمؤشر كانوا لازقين في الحد
                // (٣٩٠ — ران #498: المؤشر في آخر ٤ بكسل من الخانة). ١٠ نقط بتسيب مسافة طبيعية.
                .padding(.leading, 10)
                Text("جنيه")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.muted)
            }
            NumberHint(sentence: NumberField.read(countText).typedRefusal("المبلغ المعدود", need: .countOptional))
        }
        .padding(.horizontal, 12)
        .padding(.top, 11)
        // ٦ تحت مش ١١: البلوك اللي تحت الخانة (سطر «عجز … جنيه») بيبدأ أعلى بـ٥ نقط، وده اللي
        // بيدّي السطر مساحة يبان والكيبورد مفتوح على عرض ٣٩٣ (ران #449: كان بينزل ٤ نقط تحته).
        .padding(.bottom, 6)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card2))
        .overlay(
            RoundedRectangle(cornerRadius: 10).stroke(Theme.hairline, lineWidth: 1)
        )
    }

    // MARK: closed days

    /// أول كام يوم بتظهر في «أيام مقفولة». الباقي بيتقال في سطر تحتها.
    static let closedDaysShown = 10

    private var closedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            QuietHead(title: "أيام مقفولة")
            WhiteCard {
                if model.doc.days.isEmpty {
                    Text("لسه ما اتقفلش أي يوم. اقفل يومك من الزرار اللي فوق، وكل يوم تقفله هيتسجل هنا.")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    ForEach(Array(model.doc.days.prefix(DailyCloseView.closedDaysShown).enumerated()), id: \.offset) { index, d in
                        if index > 0 { Hairline() }
                        closedRow(d)
                    }
                    if let cut = ListCut.line(shown: DailyCloseView.closedDaysShown,
                                              total: model.doc.days.count,
                                              side: .first, unit: "يوم") {
                        Hairline()
                        Text(cut)
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 2)
                    }
                }
            }
            // **آخر كارت في الليست**: الفجوة بينه وبين التايل هي «الحجز» الحقيقي — آخر صف
            // (`day.closedRow`) نص جوه الكارت، وحشو الكارت بيتحسب في الفجوة لو اتقاس عليه.
            //
            // **`children: .contain` مش زينة.** من غيرها المعرّف على الكارت بيحوّل الصف لعنصر
            // واحد ويبلع اللي جواه: في ران #528 `day.closedRow` اختفى من الشجرة خالص (صفر ظهور
            // في اللوج)، فخلية `390-closed-bottom` وقفت عند المرساة. نفس النمط المستخدم في
            // `day.countHint` فوق.
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("day.closedCard")
        }
        .kitRow()
    }

    private func closedRow(_ d: DayRecord) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(HomeEngine.dayLabel(d.d)).font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("\(d.net < 0 ? "−" : "")\(Theme.number(abs(d.net)))")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(d.net < 0 ? Theme.red : Theme.green)
                    .environment(\.layoutDirection, .leftToRight)
            }
            Text(closedDetail(d))
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
        }
        .padding(.vertical, 4)
        // عنوان «أيام مقفولة» بيلزق في خانة العدّ فوقه، فالصورتين بيطلعوا نفس الشاشة. الصف نفسه
        // بيخلي السحب يوصل لمكان تاني (٣٩٠ — ران #453: العنوان كان على الشاشة أصلًا فالصورة
        // اترمت كتكرار و`03-day-closed` نقصت).
        .accessibilityIdentifier("day.closedRow")
    }

    private func closedDetail(_ d: DayRecord) -> String {
        var parts = ["دخل \(Theme.number(d.inn))", "خرج \(Theme.number(d.out))", "كاش \(Theme.number(d.cash))"]
        if let cnt = d.cnt {
            let dg = d.dg ?? 0
            if abs(dg) < 0.5 {
                parts.append("مطابق — عدّ \(Theme.number(cnt))")
            } else {
                parts.append("\(dg < 0 ? "عجز" : "زيادة") \(Theme.number(abs(dg))) — عدّ \(Theme.number(cnt))")
            }
        } else {
            parts.append("من غير عدّ")
        }
        return parts.joined(separator: " · ")
    }

    /// The movement's own instant, «١٠:٢٠», under its name.
    ///
    /// A movement that carries no instant says so in one quiet word instead of printing nothing: the
    /// row used to drop the line entirely, and a screen where every movement had a time but none was
    /// printed read as the time having been removed from the design. The opening balance is a carried
    /// figure with no moment of its own, so it is the one row that really has none.
    private func timeText(_ at: Double?) -> String {
        guard let at else { return "من غير وقت" }
        let date = Date(timeIntervalSince1970: at / 1000)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

// MARK: - الميزان والتقفيل

extension DailyCloseView {
    /// The counted drawer (item 44). The day may be closed without counting, so an empty box is
    /// allowed; text that is not a figure is refused, and a written zero is a mistake, not a count.
    /// The count closes the day and is written into the document, so it is never invented here.
    var countTaken: NumberField.Taken {
        NumberField.read(countText).take("المبلغ المعدود", .countOptional)
    }
    var countValue: Double? { countTaken.figure }

    /// What the count is off by against the ledger. Negative means short.
    var deficit: Double {
        guard let c = countValue else { return 0 }
        return ((c - model.drawerCash) * 100).rounded() / 100
    }

    var needsAllocation: Bool { countValue != nil && abs(deficit) >= BalanceEngine.countSlack }

    /// The allocation as the block holds it: text, because the manager types into it.
    /// It is read by the one reader — `DailyCloseEngine.allocationTotal` — and never by `Double`:
    /// the block writes `Theme.number` («31,815»), and `Double("31,815")` is `nil`, so every share
    /// of a thousand or more counted as zero and «اقفل اليوم» stayed shut (run #298).
    var allocated: Double { DailyCloseEngine.allocationTotal(allocation) }

    var remaining: Double { DailyCloseEngine.remaining(deficit: deficit, allocation: allocation) }

    var canClose: Bool { !needsAllocation || abs(remaining) < 0.005 }

    /// The allocation block's two answers, worked out once so the block stays a plain layout.
    private var deficitTitle: String { deficit < 0 ? "عجز" : "زيادة" }
    private var remainingLine: String {
        if abs(remaining) < 0.005 { return "التوزيع مظبوط" }
        return "الباقي \(Theme.number(abs(remaining))) جنيه"
    }
    private var remainingTint: Color { abs(remaining) < 0.005 ? Theme.green : Theme.red }

    var allocationBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            // سطر واحد بدل سطرين: «عجز ٢١٤ جنيه · عدّ ٦٩٠٠ من ٧١١٤». البلوك بينزل من ~٩٠ لـ~٦٠
            // نقطة، والخانة اللي تحته بتطلع معاه — من غير ما المقارنة تتشال.
            (Text("\(deficitTitle) \(Theme.number(abs(deficit))) جنيه")
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Theme.red)
             + Text(" · عدّ \(Theme.number(countValue ?? 0)) من \(Theme.number(model.drawerCash))")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .accessibilityIdentifier("day.deficit")

            HStack(spacing: 12) {
                // borderless: زرارين في صف جوه List — الزرار الافتراضي بيخلي الصف كله هو اللي
                // بيتلمس، فالدوسة على «وزّع بالتساوي» مابتنفذش، و`day.close` بيفضل مقفول لأن
                // التوزيع ماحصلش (Items44Batch3:185 — «day.close never became tappable»)
                Button("وزّع بالتساوي") { allocateEvenly() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("day.splitEven")
                Button("كله على الميس") { allocateToMays() }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.terra)
                    .buttonStyle(.borderless)
                    .accessibilityIdentifier("day.splitMays")
            }

            if allocationStarted {
                ForEach(model.allocationNames, id: \.self) { name in
                    HStack {
                        Text(name).font(.system(size: 13))
                        Spacer()
                        TextField("0", text: bindingFor(name))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 110)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }

                Text(remainingLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(remainingTint)
                    .accessibilityIdentifier("day.allocRemaining")
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
        .padding(.bottom, 10)
        .background(Theme.card2)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    func bindingFor(_ name: String) -> Binding<String> {
        Binding(
            get: { allocation[name] ?? "" },
            set: { allocation[name] = $0 }
        )
    }

    func allocateEvenly() {
        let names = model.allocationNames
        guard !names.isEmpty else { return }
        // التوزيع معناه إن العدّ خلص — الكيبورد يقفل عشان «اقفل اليوم» يبان
        countFocused = false
        // whole piastres, and whatever will not divide goes to the last name: «القرش ده عادي
        // اخر واحد ياخده», the same rule every other share in the app follows, so the day
        // close and the closing screen cannot put the same piastre on two different men
        allocationStarted = true
        let shares = BooksEngine.piastreShares(abs(deficit), count: names.count)
        allocation = [:]
        for (i, name) in names.enumerated() where i < shares.count {
            allocation[name] = Theme.number(shares[i])
        }
    }

    func allocateToMays() {
        allocationStarted = true
        allocation = ["الميس": Theme.number(abs(deficit))]
        countFocused = false
    }

    func submitClose() async {
        // a count the app cannot read, or a written zero, stops the close: the day is not closed on
        // a figure the app invented (item 44)
        if let why = countTaken.sentence { model.error = why; return }
        var map: [String: Double] = [:]
        if needsAllocation {
            for (k, v) in allocation {
                let taken = NumberField.read(v).take("توزيع العجز على \(k)", .optional)
                if let why = taken.sentence { model.error = why; return }
                if let d = taken.figure, d > 0.005 { map[k] = d }
            }
        }
        await model.closeDay(count: countValue, allocation: map)
        if model.error == nil { countText = ""; allocation = [:] }
    }

    func closedSummary(_ rec: DayRecord) -> String {
        var text: String
        if let cnt = rec.cnt {
            let dg = rec.dg ?? 0
            if abs(dg) < 0.5 {
                text = "مطابق — عدّ \(Theme.number(cnt)) والمتوقع \(Theme.number(rec.exp ?? 0))"
            } else {
                text = "\(dg < 0 ? "عجز" : "زيادة") \(Theme.number(abs(dg))) جنيه — عدّ \(Theme.number(cnt)) والمتوقع \(Theme.number(rec.exp ?? 0))"
            }
        } else {
            text = "اتقفل على كاش الدفتر (\(Theme.number(rec.cash))) من غير عدّ"
        }
        if !rec.by.isEmpty { text += " · بواسطة \(rec.by)" }
        return text
    }
}

extension Double {
    func rounded(to places: Int) -> Double {
        let p = pow(10.0, Double(places))
        return (self * p).rounded() / p
    }
}

/// One movement in the drawer's day: what it was, when, and the figure with its sign.
struct DayMovementRow: View {
    let title: String
    /// The movement's own instant, or «من غير وقت» when the row carries none: the line is always
    /// printed, so a movement without a time is stated rather than silently missing.
    let time: String
    let inflow: Double
    let outflow: Double

    private var isIn: Bool { inflow > 0 }
    private var sign: String { isIn ? "+" : "−" }
    private var amount: Double { isIn ? inflow : outflow }
    private var tint: Color { isIn ? Theme.green : Theme.red }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 14)).foregroundColor(Theme.label)
                Text(time).font(.system(size: 11)).foregroundColor(Theme.muted)
            }
            Spacer(minLength: 6)
            Text(sign + Theme.number(amount))
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(tint)
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 2)
    }
}

/// عنوان كارت العدّ ووصفه، بيتطوّوا **بالارتفاع** وهو بيكتب — مش بشرط `if`: الشرط بيعيد بناء
/// الكارت ويفقد التركيز (ران #443)، والارتفاع بيدّي الخانة ~٢٠+٢٦ نقطة تطلع بيها فوق الكيبورد.
///
/// **ليه View منفصل:** `WhiteCard` مش من الحاويات اللي `Tools/row_check.py` بيفصل عندها، فالتلات
/// ternaries اللي كانوا هنا كانوا بيتحسبوا في تعبير واحد مع اللي جوه الكارت، والفحص وقّف ران #465
/// («4 ternar(y|ies)» والحد ٢). هنا بقوا computed properties بره تعبير الـView.
private struct CountCardHead: View {
    let collapsed: Bool
    let hint: String

    /// صفر لما بيتطوى، وnil (الارتفاع الطبيعي) وهو ساكت.
    private var closedHeight: CGFloat? { collapsed ? 0 : nil }
    private var fade: Double { collapsed ? 0 : 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("عدّ الخزنة (اختياري)")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.label)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: closedHeight, alignment: .top)
                .clipped()
                .opacity(fade)
            Text(hint)
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: closedHeight, alignment: .top)
                .clipped()
                .opacity(fade)
        }
    }
}
