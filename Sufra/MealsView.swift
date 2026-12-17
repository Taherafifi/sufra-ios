import SwiftUI

/// الوجبات: the meals of the period, each with its per-head share, its guests
/// and where its ingredients came from.
struct MealsView: View {
    @EnvironmentObject var model: AppModel

    @State private var showForm = false
    @State private var pendingDelete: Meal?
    /// the template being opened as a new meal
    @State private var opened: MealTemplate?
    /// the meal being edited
    @State private var editing: Meal?

    private var templates: [MealTemplate] { TemplateEngine.all(model.rawDoc) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                summarySection
                if let err = model.error {
                    Section {
                        Text(err)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                    }
                }
                if !templates.isEmpty {
                    Section {
                        ForEach(templates) { template in
                            Button {
                                opened = template
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(template.name)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundColor(Theme.label)
                                        Text("\(template.ings.count) مكوّن · \(template.eaters.count) أكلوا")
                                            .font(.system(size: 10)).foregroundColor(Theme.muted)
                                    }
                                    Spacer()
                                    Image(systemName: "plus.circle")
                                        .foregroundColor(Theme.terra)
                                }
                            }
                            .listRowBackground(Theme.card)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    Task { await removeTemplate(template) }
                                } label: {
                                    Label("امسح القالب", systemImage: "trash")
                                }
                            }
                        }
                    } header: {
                        Text("وجبات محفوظة")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    } footer: {
                        Text("دوس على وجبة محفوظة تفتح وجبة جديدة بنفس المكوّنات.")
                    }
                }
                if model.doc.meals.isEmpty {
                    Section {
                        Text("مفيش وجبات مسجلة. اضغط + وسجّل أول وجبة.")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                } else {
                    Section {
                        ForEach(MealEngine.rows(model.doc), id: \.meal.id) { row in
                            mealRow(row)
                                // a row that shows a meal opens that meal: the swipe menu used to be
                                // the only road to «تعديل», which meant three taps to fix one line
                                .contentShape(Rectangle())
                                .onTapGesture { editing = row.meal }
                                .listRowBackground(Theme.card)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        pendingDelete = row.meal
                                    } label: {
                                        Label("احذف", systemImage: "trash")
                                    }
                                    Button {
                                        editing = row.meal
                                    } label: {
                                        Label("تعديل", systemImage: "pencil")
                                    }
                                    .tint(Theme.terra)
                                    Button {
                                        Task { await saveTemplate(row.meal) }
                                    } label: {
                                        Label("كقالب", systemImage: "square.on.square")
                                    }
                                    .tint(Theme.gold)
                                    if MealEdit.hasGas(row.meal) {
                                        Button {
                                            Task { _ = await model.reverseMealGas(row.meal) }
                                        } label: {
                                            Label("رجّع توزيع الغاز", systemImage: "arrow.uturn.backward")
                                        }
                                        .tint(Theme.red)
                                    }
                                }
                        }
                    } header: {
                        Text("الوجبات")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.muted)
                    }
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .refreshable { await model.loadInventory() }
            .accessibilityIdentifier("meal.root")
        }
        .navigationTitle("الوجبات")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    NavigationLink { MealPlanView() } label: { Label("الجدول", systemImage: "calendar") }
                    NavigationLink { SuggestView() } label: { Label("اقتراح", systemImage: "lightbulb") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityIdentifier("meals.more")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showForm = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityIdentifier("meal.add")
            }
        }
        .sheet(isPresented: $showForm) {
            MealFormView()
                .environmentObject(model)
        }
        .sheet(item: $opened) { template in
            MealFormView(template: template)
                .environmentObject(model)
        }
        .sheet(item: $editing) { meal in
            MealFormView(editing: meal)
                .environmentObject(model)
        }
        .confirmationDialog("تحذف الوجبة دي؟", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible) {
            Button("احذف", role: .destructive) {
                if let m = pendingDelete {
                    Task { await model.deleteMeal(m) }
                }
                pendingDelete = nil
            }
            Button("إلغاء", role: .cancel) { pendingDelete = nil }
        }
    }

    private var summarySection: some View {
        let s = MealEngine.summary(model.doc)
        return Section {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(s.count) وجبة · \(Theme.number(s.portions)) نصيب")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                    Text("متوسط الفرد \(Theme.number(s.average))")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                }
                Spacer()
                Text(Theme.number(s.cost))
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Theme.terra)
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("meal.cost")
                Text("جنيه").font(.system(size: 12)).foregroundColor(Theme.muted)
            }
            .padding(.vertical, 6)
            .listRowBackground(Theme.card)
        }
    }

    /// «كقالب»: the dish is kept, so it can be logged again without retyping it. A template of the
    /// same name is replaced, which is the web app's rule.
    private func saveTemplate(_ meal: Meal) async {
        let id = "t" + String(UUID().uuidString.prefix(8))
        _ = await model.writeDoc("حفظ وجبة كقالب: " + meal.name) { doc in
            doc = TemplateEngine.saved(doc, from: meal, id: id)
        }
    }

    private func removeTemplate(_ template: MealTemplate) async {
        _ = await model.writeDoc("مسح قالب: " + template.name) { doc in
            doc = TemplateEngine.removed(doc, id: template.id)
        }
    }

    private func mealRow(_ row: MealRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(row.meal.name).font(.system(size: 15, weight: .semibold))
                if row.meal.sub {
                    Text("مدعومة")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.gold)
                }
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Theme.number(row.food))
                        .font(.system(size: 15, weight: .semibold))
                        .environment(\.layoutDirection, .leftToRight)
                    if row.gas > 0.005 {
                        Text("+ غاز \(Theme.number(row.gas))")
                            .font(.system(size: 10))
                            .foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
            Text(HomeEngine.dayLabel(row.meal.date) + " · " + MealEngine.typeLabel(row.meal.t)
                 + " · " + Theme.number(row.portions) + " نصيب · للفرد " + Theme.number(row.perHead))
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
            Text("\(MealEngine.ingredientsLine(row.meal)) · \(row.kind)")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
            let guests = MealEngine.guestLine(row.meal)
            if !guests.isEmpty {
                Text(guests)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.terra.opacity(0.8))
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - the form

/// The ingredient as a choice, not a typed word: the store's own two shelves, with what is left of
/// each. The web app's meal form is a select over the same two groups, and typing a name that is not in
/// the store is what put a meal against an item that was never bought.
struct IngredientPicker: View {
    let doc: BattalionData
    @Binding var line: MealDraft.Line

    var body: some View {
        Menu {
            Button("اختار الصنف") { line.n = "" }
            let food = ItemNames.foodOptions(doc)
            if !food.isEmpty {
                Section("مشتريات (بفلوس)") {
                    ForEach(food, id: \.name) { item in
                        Button(item.label) {
                            line.n = item.name
                            line.s = "b"
                        }
                    }
                }
            }
            let issued = ItemNames.issuedOptions(doc)
            if !issued.isEmpty {
                Section("صرف (من غير فلوس)") {
                    ForEach(issued, id: \.name) { item in
                        Button(item.label) {
                            line.n = item.name
                            line.s = "i"
                        }
                    }
                }
            }
            if food.isEmpty && issued.isEmpty {
                Text("مفيش أصناف في المخزن. سجّل المشتريات الأول.")
            }
        } label: {
            HStack(spacing: 6) {
                Text(line.n.isEmpty ? "اختار الصنف" : line.n)
                    .font(.system(size: 14))
                    .foregroundColor(line.n.isEmpty ? Theme.muted : Theme.label)
                Spacer(minLength: 4)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Theme.muted)
            }
        }
        .accessibilityIdentifier("meal.ingredient")
    }
}

struct MealDraft {
    init() {}

    /// The form opened on a meal that already exists: every field comes back the way it was
    /// written, so an edit starts from the meal and not from an empty page.
    init(meal: Meal) {
        date = meal.date
        type = meal.t
        name = meal.name
        eaters = Set(meal.eaters)
        sub = meal.sub
        if let guest = meal.guest {
            guestCount = guest.n > 0 ? NumberText.plain(guest.n) : ""
            guestMode = guest.mode.isEmpty ? "f" : guest.mode
            host = guest.host
            guestWho = guest.who
        }
        if let cents = meal.gasCents, cents > 0 {
            gasAmount = NumberText.plain(cents / 100)
        }
        lines = meal.ings.map { ing in
            var line = Line()
            line.n = ing.n
            let qty = ing.use ?? ing.q ?? 0
            line.q = qty > 0 ? NumberText.plain(qty) : ""
            line.p = ing.p > 0 ? NumberText.plain(ing.p) : ""
            line.s = ing.s.isEmpty ? "b" : ing.s
            line.pieces = ing.b == "c"
            return line
        }
        if meal.ings.isEmpty {
            flatTotal = NumberText.plain(meal.total)
        }
    }

    var date = ""
    var type = "l"
    var name = ""
    var eaters: Set<String> = []
    var sub = false
    var guestCount = ""
    /// f = on the mess, c = cash, o = on the host
    var guestMode = "f"
    var host = ""
    var guestWho = ""
    var flatTotal = ""
    /// what this meal burned from the open cylinder, in pounds
    var gasAmount = ""
    var lines: [Line] = []

    struct Line: Identifiable {
        let id = UUID()
        var n = ""
        var q = ""
        var p = ""
        /// b = stock, i = issued
        var s = "b"
        var pieces = false
    }

    func num(_ s: String) -> Double {
        let t = s.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "\u{066B}", with: ".")
            .replacingOccurrences(of: "\u{066C}", with: "")
            .replacingOccurrences(of: ",", with: "")
        return Double(t) ?? 0
    }

    var total: Double {
        let used = lines.filter { !$0.n.isEmpty && num($0.q) > 0 }
        if used.isEmpty { return num(flatTotal) }
        return used.reduce(0.0) { $0 + num($1.q) * num($1.p) }
    }

    /// the meal's gas in piastres, the unit the document stores
    var gasCents: Double { (num(gasAmount) * 100).rounded() }

    var guestN: Double { max(0, floor(num(guestCount))) }

    var portions: Double { Double(eaters.count) + guestN }

    var perHead: Double {
        if sub { return 0 }
        return MealEngine.perHead(total: total, units: portions)
    }

    /// What a supported meal costs each officer: the Mays carries the cost and every officer on
    /// the books takes an equal share of it, the way BalanceEngine.accounts divides the subsidy.
    func subsidyEach(officers: Double) -> Double {
        guard sub, officers > 0 else { return 0 }
        return total / officers
    }
}

struct MealFormView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    /// when the form is opened from a saved dish, the dish it fills itself from
    private let template: MealTemplate?
    /// when the form is opened on a meal that exists, the meal it edits
    private let editing: Meal?

    /// written out because the draft is private: the generated memberwise initializer would be
    /// private too, and MealsView could not open the form with a dish.
    init(template: MealTemplate? = nil, editing: Meal? = nil) {
        self.template = template
        self.editing = editing
    }

    @State private var draft = MealDraft()
    @State private var saving = false
    @State private var filled = false

    private struct Choice: Identifiable { let id: String; let label: String }
    private let types = [Choice(id: "b", label: "فطار"),
                         Choice(id: "l", label: "غداء"),
                         Choice(id: "d", label: "عشاء")]
    private let guestModes = [Choice(id: "f", label: "ضيوف مش تابعين لحد"),
                              Choice(id: "c", label: "الضيف بيدفع كاش"),
                              Choice(id: "o", label: "على ضابط (المضيف)")]

    /// A form opened to edit fills from that meal; one opened from a saved dish fills from the
    /// dish; a new one stays empty.
    private func fill() {
        guard !filled else { return }
        if let editing {
            filled = true
            draft = MealDraft(meal: editing)
            return
        }
        fillFromTemplate()
    }

    /// A saved dish fills the form once: its name, its type, who ate it, and its ingredient
    /// lines. The date, the guests and the gas stay empty — a template is the dish, not the day.
    private func fillFromTemplate() {
        guard !filled, let template else { return }
        filled = true
        let fields = TemplateEngine.fields(template)
        draft.name = fields.name
        draft.type = fields.type
        draft.eaters = Set(fields.eaters)
        draft.lines = fields.lines.map { line in
            var row = MealDraft.Line()
            row.n = line.n
            row.q = line.q
            row.p = line.p
            row.s = line.s
            row.pieces = line.pieces
            return row
        }
    }

    /// The share of a supported meal that lands on each officer, in the same figure the
    /// accounts charge them.
    private var subsidyEach: Double {
        draft.subsidyEach(officers: BalanceEngine.accounts(model.doc).count)
    }

    /// Whose money the guests land on, said under the picker — this is the only place he
    /// decides who pays for them.
    private func guestConsequence(_ mode: String) -> String {
        switch mode {
        case "c": return "بيدفعوا كاش: نصيبهم بيدخل الخزنة، ومش بيتحمّل على حد."
        case "o": return "على المضيف: نصيب ضيوفه بيتحسب على الضابط اللي مختاره."
        default: return "مش تابعين لحد: نصيبهم على الميس، بيتحسب مصروف عليه."
        }
    }

    /// One row per officer for «مين أكل»: the leave check and the tick are worked out here, once,
    /// so the row body is a plain layout.
    private var eaterRows: [MealEaterRow] {
        let day = draft.date.isEmpty ? model.today : draft.date
        return model.doc.officers.map { officer in
            MealEaterRow(id: officer.id,
                         name: officer.name,
                         away: RosterEngine.onLeave(model.doc, officerID: officer.id, date: day) != nil,
                         eaten: draft.eaters.contains(officer.id))
        }
    }

    private func toggleEater(_ row: MealEaterRow) {
        if draft.eaters.contains(row.id) {
            draft.eaters.remove(row.id)
        } else {
            draft.eaters.insert(row.id)
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                // the reason a save was refused goes where the eye already is: «سجّل» sits in the
                // toolbar above this form, and the same line at the bottom of a long form was a button
                // that did nothing as far as the man pressing it could tell
                if let err = model.error {
                    Section {
                        Text(err).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                            .accessibilityIdentifier("meal.error")
                    }
                }
                Section {
                    TextField("اسم الوجبة", text: $draft.name)
                        .accessibilityIdentifier("meal.name")
                    Picker("النوع", selection: $draft.type) {
                        ForEach(types) { Text($0.label).tag($0.id) }
                    }
                    TextField("التاريخ", text: $draft.date)
                        .accessibilityIdentifier("meal.date")
                    Toggle("وجبة مدعومة", isOn: $draft.sub)
                    if draft.sub {
                        Text("مجانية للي أكلها، وتكلفتها بتتقسم بالتساوي على كل الضباط — فاللي ماكلش بيدفع نصيب اللي أكل.")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    }
                } header: {
                    Text("الوجبة").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    ForEach($draft.lines) { $line in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                IngredientPicker(doc: model.doc, line: $line)
                                Picker("", selection: $line.s) {
                                    Text("مخزن").tag("b")
                                    Text("صرف").tag("i")
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                                // a picked item carries its own shelf, the way the web app locks it
                                .disabled(!line.n.isEmpty)
                            }
                            HStack {
                                TextField("الكمية", text: $line.q)
                                    .keyboardType(.decimalPad)
                                TextField("سعر الوحدة", text: $line.p)
                                    .keyboardType(.decimalPad)
                            }
                        }
                    }
                    .onDelete { idx in draft.lines.remove(atOffsets: idx) }
                    Button {
                        draft.lines.append(MealDraft.Line())
                    } label: {
                        Label("ضيف صنف", systemImage: "plus.circle")
                    }
                    .accessibilityIdentifier("meal.addLine")
                    if draft.lines.isEmpty {
                        TextField("أو اكتب تكلفة الوجبة جاهزة", text: $draft.flatTotal)
                            .keyboardType(.decimalPad)
                    }
                } header: {
                    Text("المكونات").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    ForEach(eaterRows) { row in
                        MealEaterRowView(row: row, onToggle: { toggleEater(row) })
                    }
                    Text("\(draft.eaters.count) من \(model.doc.officers.count) ضابط")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                } header: {
                    Text("مين أكل").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    TextField("عدد الضيوف", text: $draft.guestCount)
                        .keyboardType(.numberPad)
                    if draft.guestN > 0 {
                        Picker("الضيوف", selection: $draft.guestMode) {
                            ForEach(guestModes) { Text($0.label).tag($0.id) }
                        }
                        Text(guestConsequence(draft.guestMode))
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                        if draft.guestMode == "o" {
                            Picker("المضيف", selection: $draft.host) {
                                Text("اختار الضابط").tag("")
                                ForEach(model.doc.officers, id: \.id) { Text($0.name).tag($0.id) }
                            }
                        }
                        TextField("اسم الضيف (اختياري)", text: $draft.guestWho)
                    }
                } header: {
                    Text("الضيوف").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    HStack {
                        Text("إجمالي التكلفة")
                        Spacer()
                        Text(Theme.number(draft.total))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    HStack {
                        // a supported meal is not free: its cost comes off the Mays and is
                        // shared equally over every officer on the books, which is what the
                        // accounts charge — so say that instead of «مش على الضباط»
                        Text(draft.sub
                             ? "مدعومة — التكلفة على الميس وبتتوزع على كل الضباط"
                             : "نصيب كل واحد من الـ \(Theme.number(draft.portions))")
                        Spacer()
                        Text(Theme.number(draft.sub ? subsidyEach : draft.perHead))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                } header: {
                    Text("الحساب").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    if let cylinder = GasSource.active(model.doc) {
                        HStack {
                            Text("غاز من الأنبوبة")
                            Spacer()
                            TextField("٠", text: $draft.gasAmount)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 100)
                                .environment(\.layoutDirection, .leftToRight)
                                .accessibilityIdentifier("meal.gas")
                        }
                        Text("الباقي في الأنبوبة \(Theme.number(cylinder.remainingCents / 100)) جنيه. اللي تكتبه هنا بيتقسم على اللي أكلوا، وبيتخصم من الأنبوبة.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                        if draft.gasCents > 0 && !draft.eaters.isEmpty {
                            Text("نصيب الواحد غاز \(Theme.number(draft.gasCents / 100 / Double(draft.eaters.count))) جنيه")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                        }
                    } else {
                        Text("مفيش أنبوبة غاز مفتوحة، فمفيش غاز يتحسب على الوجبة دي. سجّل الأنبوبة من المشتريات لو الوجبة استخدمت غاز.")
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                    }
                } header: {
                    Text("غاز").font(.system(size: 12, weight: .semibold))
                }

            }
            .keyboardDone()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(editing == nil ? "وجبة جديدة" : "تعديل وجبة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "بيحفظ..." : (editing == nil ? "سجّل" : "احفظ")) {
                        Task { await save() }
                    }
                    .disabled(saving)
                    .accessibilityIdentifier("meal.save")
                }
            }
            .onAppear {
                fill()
                if draft.date.isEmpty { draft.date = model.today }
                if draft.name.isEmpty { draft.name = "وجبة" }
            }
        }
            // the save error belongs to the attempt, not to the screen behind the sheet: it goes
            // when the sheet goes, and a fresh sheet never opens on the last one's failure
            .onAppear { model.error = nil }
            .onDisappear { model.error = nil }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let ok: Bool
        if let editing {
            ok = await model.updateMeal(editing, draft: draft)
        } else {
            ok = await model.saveMeal(draft)
        }
        if ok { dismiss() }
    }
}

/// A row of «مين أكل»: the officer, whether he is on leave that day, and whether the meal has him.
struct MealEaterRow: Identifiable {
    let id: String
    let name: String
    let away: Bool
    let eaten: Bool
}

struct MealEaterRowView: View {
    let row: MealEaterRow
    let onToggle: () -> Void

    private var tick: String { row.eaten ? "checkmark.circle.fill" : "circle" }
    private var tint: Color { row.eaten ? Theme.green : Theme.muted }

    var body: some View {
        Button(action: onToggle) {
            HStack {
                Text(row.name).foregroundColor(Theme.label)
                if row.away {
                    Text("(إجازة)")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.terra)
                }
                Spacer()
                Image(systemName: tick).foregroundColor(tint)
            }
        }
    }
}
