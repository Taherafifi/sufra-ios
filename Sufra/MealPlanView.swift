import SwiftUI

/// الجدول: the month's meals by day and type, the plan written ahead of time, and a
/// «سجّل» in every empty slot. On a phone the month is a week at a time rather than a grid.
struct MealPlanView: View {
    @EnvironmentObject var model: AppModel

    /// the plan line a save would replace, asked about before anything is written (١٤٢)
    @State private var overwriting: PlanOverwrite?
    /// nil = الأسبوع الحالي: الشاشة بتفتح على الأسبوع اللي فيه النهاردة (١٤١)، والأسهم بتقف
    /// عند أول أسبوع في الحساب وعند آخر أسبوع مسموح. تنقّل في الواجهة بس، مفيش أي كتابة.
    @State private var weekOffset: Int? = nil
    @State private var details: Meal?

    private let types = [("b", "فطار"), ("l", "غداء"), ("d", "عشاء")]

    private var dayFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }

    /// أول يوم في الحساب: بداية الفترة، أو النهاردة لو المستند لسه من غير فترة.
    private var accountStart: Date {
        dayFormatter.date(from: model.doc.perStart.isEmpty ? model.today : model.doc.perStart) ?? Date()
    }

    /// رقم الأسبوع اللي فيه النهاردة، محسوب من أول يوم في الحساب.
    private var currentWeek: Int {
        let today = dayFormatter.date(from: model.today) ?? Date()
        let days = Calendar.current.dateComponents([.day], from: accountStart, to: today).day ?? 0
        return max(0, days / 7)
    }

    /// الأسبوع اللي على الشاشة: اللي اختاره بالأسهم، أو الأسبوع الحالي قبل أي دوسة.
    private var offset: Int { weekOffset ?? currentWeek }

    /// حدود التنقّل: من أول أسبوع في الحساب لحد ٨ أسابيع بعد الأسبوع الحالي.
    private var lastWeek: Int { currentWeek + 8 }
    private var canGoBack: Bool { offset > 0 }
    private var canGoForward: Bool { offset < lastWeek }

    private var days: [String] {
        // seven days from the start of the period, moved by the week arrows
        let calendar = Calendar.current
        let start = calendar.date(byAdding: .day, value: offset * 7, to: accountStart) ?? accountStart
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
            .map { dayFormatter.string(from: $0) }
    }

    private var plan: [String: String] { model.rawDoc["plan"] as? [String: String] ?? [:] }

    private func meal(_ day: String, _ type: String) -> Meal? {
        model.doc.meals.first { $0.date == day && $0.t == type }
    }

    private func planKey(_ day: String, _ type: String) -> String { day + "|" + type }

    var body: some View {
        ScreenList("mealplan.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: MealPlanView
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                HStack {
                    // borderless: جوّه صف ليستة الزرار الافتراضي بيتلمس مع الصف ومابيشغّلش عمله
                    // — نفس اللي حصل في صفوف المزيد وأزرار الأعضاء. والخط ١٤ كان صغير على الدوس.
                    Button("الأسبوع اللي فات") { weekOffset = offset - 1 }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(canGoBack ? Theme.terra : Theme.muted)
                        .buttonStyle(.borderless)
                        .disabled(!canGoBack)
                        .accessibilityIdentifier("mealplan.weekBack")
                    Spacer()
                    Text(days.first.map { HomeEngine.dayLabel($0) } ?? "").font(.system(size: 12)).foregroundColor(Theme.muted)
                        .environment(\.layoutDirection, .leftToRight)
                    Spacer()
                    Button("الأسبوع الجاي") { weekOffset = offset + 1 }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(canGoForward ? Theme.terra : Theme.muted)
                        .buttonStyle(.borderless)
                        .disabled(!canGoForward)
                        .accessibilityIdentifier("mealplan.weekForward")
                }
                .listRowBackground(Theme.card)
            }


            ForEach(days, id: \.self) { day in
                KitSection(HomeEngine.dayLabel(day)) {
                    ForEach(types, id: \.0) { type in
                        let existing = meal(day, type.0)
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(type.1).font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                                Spacer()
                                if let existing {
                                    Text(existing.name)
                                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.label)
                                    Text("· \(MealEngine.kind(existing))")
                                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                                    Text("· للفرد \(Theme.number(FinanceEngine.perHead(existing)))")
                                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                                        .environment(\.layoutDirection, .leftToRight)
                                }
                            }
                            if let existing {
                                Button("تفاصيل") { details = existing }
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                            }
                            if existing == nil {
                                // the draft lives on the model: a line typed here survives leaving the
                                // screen instead of disappearing with the view (١٤٣)
                                TextField("المخطط (اختياري)",
                                          text: Binding(get: { model.planDraft.text(for: planKey(day, type.0),
                                                                                  saved: plan[planKey(day, type.0)] ?? "") },
                                                        set: { model.planDraft.set($0, for: planKey(day, type.0)) }))
                                    .font(.system(size: 12))
                                    .textFieldStyle(.roundedBorder)
                                    .accessibilityIdentifier("plan.text.\(day).\(type.0)")
                                HStack(spacing: 10) {
                                    Button("سجّل") { Task { await savePlan(day, type.0) } }
                                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                                        // إثبات الدوس: الزرار ده جوه قايمة الأيام، ومن غير اسم مفيش
                                        // UI test يقدر يلمسه ويتأكد إن الضغطة بتوصل (١٦٦)
                                        .accessibilityIdentifier("plan.save.\(day).\(type.0)")
                                    // what the button does, said in the same slot: it writes the planned
                                    // dish for this slot. It never opened الوجبات, and the promise said it
                                    // did (١٧٩).
                                    Text(planGate(day, type.0)
                                         ?? "بيحفظ اسم الأكلة المخططة لليوم ده")
                                        .font(.system(size: 10)).foregroundColor(Theme.muted)
                                }
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }

            }

        }
        .navigationTitle("الجدول")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $details) { meal in
            MealDetailsSheet(opened: meal).environmentObject(model)
        }
        .confirmationDialog("فيه خطة مكتوبة في اليوم ده",
                            isPresented: Binding(get: { overwriting != nil },
                                                 set: { if !$0 { overwriting = nil } }),
                            titleVisibility: .visible) {
            Button("استبدل الخطة", role: .destructive) {
                // taken before the dialog closes, like every other decision on a row (٢٦٠/٢٦١)
                if let target = overwriting {
                    overwriting = nil
                    Task { await writePlan(target.day, target.type, target.new) }
                }
            }
            Button("سيبها زي ما هي", role: .cancel) { overwriting = nil }
        } message: {
            Text("المكتوب دلوقتي: " + (overwriting?.old ?? "") + ". لو كمّلت، ده هيحل محله.")
        }
    }

    /// The slot a save would write over, held so the question can be asked with the old words in it.
    private struct PlanOverwrite: Identifiable {
        let key: String
        let day: String
        let type: String
        let old: String
        let new: String
        var id: String { key }
    }

    /// Why «سجّل» in one slot cannot act, or nil when it can (١٦٦).
    private func planGate(_ day: String, _ type: String) -> String? {
        let key = planKey(day, type)
        return ActionReply.blocked([(model.planDraft.text(for: key, saved: plan[key] ?? ""),
                                     "اكتب الخطة الأول.")])
    }

    private func savePlan(_ day: String, _ type: String) async {
        let key = planKey(day, type)
        let text = model.planDraft.text(for: key, saved: plan[key] ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        // a plan already written by hand is not replaced quietly: ask first (١٤٢)
        if let old = model.planDraft.replaced(key: key, saved: plan[key] ?? "", with: text) {
            overwriting = PlanOverwrite(key: key, day: day, type: type, old: old, new: text)
            return
        }
        await writePlan(day, type, text)
    }

    private func writePlan(_ day: String, _ type: String, _ text: String) async {
        let key = planKey(day, type)
        _ = await model.writeDoc("خطة \(day) \(type == "b" ? "فطار" : type == "l" ? "غداء" : "عشاء"): \(text)") { doc in
            var plan = doc["plan"] as? [String: String] ?? [:]
            plan[key] = text
            doc["plan"] = plan
        }
        model.planDraft.clear(key)
    }
}

/// تفاصيل الوجبة: the ingredients with their source and cost, what the meal cost in total, and
/// who ate it and what each of them carries — the sheet the web app opens from a cell.
struct MealDetailsSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    /// الوجبة زي ما كانت وقت الفتح — الورقة بتقرا الوجبة الحالية من المستند بنفس الـid.
    let opened: Meal
    /// ١٤٤ — الورقة كانت شايلة `let meal` وبتفضل بيه، فبعد «تعديل الوجبة» كانت بتفضل بأرقام
    /// الوجبة القديمة لحد ما تتقفل وتتفتح. بقت تقرا الحالية من المستند في كل رسمة.
    private var meal: Meal { MealEngine.current(model.doc, opened) }
    /// the meal opened for editing from this sheet, which is also how a chat's meal card gets
    /// «تعديل الوجبة»
    @State private var editing = false

    /// His name, or a plain label: an eater who has left the roll still has to read as a man,
    /// never as a raw id.
    private func officer(_ id: String) -> String {
        let name = model.doc.officers.first { $0.id == id }?.name ?? ""
        return name.isEmpty ? "ضابط مش في القايمة" : name
    }

    private var eaters: [String] { meal.eaters.map(officer) }

    private var total: Double { MealEngine.total(meal) }

    var body: some View {
        NavigationStack {
            ScreenList("meal.details") {
                KitSection {
                    CardBox {
                        Text(meal.name + " · " + MealEngine.typeLabel(meal.t) + " · " + MealEngine.kind(meal))
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                        Text(HomeEngine.dayLabel(meal.date))
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .listRowBackground(Theme.card)
                }


                if !meal.ings.isEmpty {
                    KitSection("المكونات") {
                        ForEach(Array(meal.ings.enumerated()), id: \.offset) { _, ing in
                            let qty = ing.use ?? ing.q ?? 0
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ing.n).font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(Theme.label)
                                    Text(Theme.number(qty) + (ing.b == "c" ? " قطعة" : "")
                                         + " · " + (ing.s == "i" ? "صرف" : "مشتريات"))
                                        .font(.system(size: 10)).foregroundColor(Theme.muted)
                                }
                                Spacer()
                                Text(ing.s == "i"
                                     ? "بدون سعر"
                                     : Theme.number(qty * ing.p) + " (" + Theme.number(ing.p) + " للواحدة)")
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            .listRowBackground(Theme.card)
                        }
                    }

                }

                KitSection("الحساب") {
                    TextLine(label: "إجمالي التكلفة", value: Theme.number(total) + " جنيه")
                        .listRowBackground(Theme.card)
                    if meal.sub {
                        TextLine(label: "مدعومة، موزعة على كل الضباط", value: "")
                            .listRowBackground(Theme.card)
                    } else {
                        TextLine(label: "نصيب كل ضابط", value: Theme.number(FinanceEngine.perHead(meal)) + " جنيه")
                            .listRowBackground(Theme.card)
                    }
                    // the arithmetic the list row used to carry: the food split over the shares, so
                    // the per-head figure can be checked rather than trusted
                    if !meal.sub, MealEngine.portions(meal) > 0.005 {
                        Text(Theme.number(MealEngine.foodCost(meal)) + " جنيه ÷ "
                             + Theme.number(MealEngine.portions(meal)) + " نصيب = "
                             + Theme.number(FinanceEngine.perHead(meal)) + " للفرد")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                            .listRowBackground(Theme.card)
                    }
                    let guests = MealEngine.guestLine(meal)
                    if !guests.isEmpty {
                        Text(guests).font(.system(size: 11)).foregroundColor(Theme.terra.opacity(0.8))
                            .listRowBackground(Theme.card)
                    }
                    if MealEngine.gasCost(meal) > 0 {
                        TextLine(label: "غاز الأنبوبة",
                                 value: Theme.number(MealEngine.gasCost(meal)) + " جنيه")
                            .listRowBackground(Theme.card)
                        ForEach(Array(meal.gasShares.enumerated()), id: \.offset) { _, share in
                            TextLine(label: "نصيب الغاز — " + officer(share.id),
                                     value: Theme.number(share.cents / 100) + " جنيه")
                                .listRowBackground(Theme.card)
                        }
                    }
                }


                KitSection("الآكلين") {
                    if eaters.isEmpty {
                        Text("مفيش آكلين مسجلين.").font(.system(size: 12)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    } else {
                        ForEach(Array(eaters.enumerated()), id: \.offset) { _, name in
                            TextLine(label: name,
                                     value: meal.sub ? "—" : Theme.number(FinanceEngine.perHead(meal)) + " جنيه")
                                .listRowBackground(Theme.card)
                        }
                    }
                }

            }
            .navigationTitle("تفاصيل الوجبة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("تعديل الوجبة") { editing = true }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .accessibilityIdentifier("meal.edit")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("إغلاق") { dismiss() }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                }
            }
            .sheet(isPresented: $editing) {
                MealFormView(editing: meal)
                    .environmentObject(model)
            }
        }
    }
}

extension Meal: Identifiable {}
