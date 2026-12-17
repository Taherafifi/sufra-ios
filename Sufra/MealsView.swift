import SwiftUI

/// الوجبات: the meals of the period, each with its per-head share, its guests
/// and where its ingredients came from.
struct MealsView: View {
    @EnvironmentObject var model: AppModel

    @State private var showForm = false
    @State private var pendingDelete: Meal?
    @State private var templates = false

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
                                .listRowBackground(Theme.card)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        pendingDelete = row.meal
                                    } label: {
                                        Label("احذف", systemImage: "trash")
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
            Text("\(row.meal.date) · \(MealEngine.typeLabel(row.meal.t)) · \(Theme.number(row.portions)) نصيب · للفرد \(Theme.number(row.perHead))")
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

struct MealDraft {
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

    @State private var draft = MealDraft()
    @State private var saving = false

    private struct Choice: Identifiable { let id: String; let label: String }
    private let types = [Choice(id: "b", label: "فطار"),
                         Choice(id: "l", label: "غداء"),
                         Choice(id: "d", label: "عشاء")]
    private let guestModes = [Choice(id: "f", label: "ضيوف مش تابعين لحد"),
                              Choice(id: "c", label: "الضيف بيدفع كاش"),
                              Choice(id: "o", label: "على ضابط (المضيف)")]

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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("اسم الوجبة", text: $draft.name)
                        .accessibilityIdentifier("meal.name")
                    Picker("النوع", selection: $draft.type) {
                        ForEach(types) { Text($0.label).tag($0.id) }
                    }
                    TextField("التاريخ", text: $draft.date)
                        .environment(\.layoutDirection, .leftToRight)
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
                                TextField("الصنف", text: $line.n)
                                Picker("", selection: $line.s) {
                                    Text("مخزن").tag("b")
                                    Text("صرف").tag("i")
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                            }
                            HStack {
                                TextField("الكمية", text: $line.q)
                                    .keyboardType(.decimalPad)
                                    .environment(\.layoutDirection, .leftToRight)
                                TextField("سعر الوحدة", text: $line.p)
                                    .keyboardType(.decimalPad)
                                    .environment(\.layoutDirection, .leftToRight)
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
                            .environment(\.layoutDirection, .leftToRight)
                    }
                } header: {
                    Text("المكونات").font(.system(size: 12, weight: .semibold))
                }

                Section {
                    ForEach(model.doc.officers, id: \.id) { o in
                        let away = RosterEngine.onLeave(model.doc, officerID: o.id,
                                                        date: draft.date.isEmpty ? model.today : draft.date) != nil
                        Button {
                            if draft.eaters.contains(o.id) {
                                draft.eaters.remove(o.id)
                            } else {
                                draft.eaters.insert(o.id)
                            }
                        } label: {
                            HStack {
                                Text(o.name).foregroundColor(Theme.label)
                                if away {
                                    Text("(إجازة)")
                                        .font(.system(size: 11))
                                        .foregroundColor(Theme.terra)
                                }
                                Spacer()
                                Image(systemName: draft.eaters.contains(o.id) ? "checkmark.circle.fill" : "circle")
                                    .foregroundColor(draft.eaters.contains(o.id) ? Theme.green : Theme.muted)
                            }
                        }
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
                        .environment(\.layoutDirection, .leftToRight)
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

                if let err = model.error {
                    Section {
                        Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("وجبة جديدة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "بيحفظ..." : "سجّل") {
                        Task { await save() }
                    }
                    .disabled(saving)
                    .accessibilityIdentifier("meal.save")
                }
            }
            .onAppear {
                if draft.date.isEmpty { draft.date = model.today }
                if draft.name.isEmpty { draft.name = "وجبة" }
            }
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        let ok = await model.saveMeal(draft)
        if ok { dismiss() }
    }
}
