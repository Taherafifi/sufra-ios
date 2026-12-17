import SwiftUI

/// رصيد البداية: what was already in the Mays before the app was used — the cash in the drawer,
/// the goods in the store item by item with their unit and unit value, money in people's hands,
/// a shortage that predates the app, what is owed to suppliers, and what officers already owe.
///
/// It writes into the document's own fields, the ones every other screen reads: `cash0`, `ost`,
/// `cl` as «oadv», `short`, `odebt`, `odue`. The web app keeps its opening in exactly those
/// places, so an opening entered here is the opening the accounts and the closing equation see.
struct OpeningBalanceView: View {
    @EnvironmentObject var model: AppModel

    @State private var cash = ""
    @State private var gas = ""
    @State private var gasCount = ""
    @State private var item = ""
    @State private var itemUnit = ""
    @State private var itemQty = ""
    @State private var itemValue = ""
    @State private var person = ""
    @State private var personAmount = ""
    @State private var supplier = ""
    @State private var supplierAmount = ""
    @State private var officer = ""
    @State private var officerAmount = ""
    @State private var shortage = ""
    @State private var shortageWhy = ""

    private var openingStock: [OpeningItem] { model.doc.opening }
    private var inHands: [Custody] { model.doc.custodies.filter { $0.kind == "oadv" } }
    private var supplierDebts: [SupplierDebt] { model.doc.supplierDebts }
    private var officerDues: [OfficerDue] { model.doc.officerDues }
    private var shortages: [Shortage] { model.doc.shortages }

    private var stockValue: Double {
        openingStock.reduce(0.0) { $0 + $1.q * $1.uv }
    }
    private var assets: Double {
        model.doc.cash0 + stockValue + parseNumber(gas)
            + inHands.reduce(0.0) { $0 + $1.amount }
            + officerDues.reduce(0.0) { $0 + $1.amount }
            + shortages.reduce(0.0) { $0 + $1.total }
        // supplier debt is what the mess owes, not something it holds: the goods it bought are
        // already in the stock above, so counting the debt as an asset showed the gap twice
    }
    private var maisBase: Double { FinanceEngine.depositsCash(model.doc) }
    private var supplierDebtTotal: Double { supplierDebts.reduce(0.0) { $0 + $1.amount } }
    /// What came in, less what the opening holds. Goods bought on credit are in the stock above and
    /// the debt for them is money the mess owes, so the debt is added to the money that came in:
    /// without it an opening with any credit purchase could never be saved, and the gap it showed
    /// was the debt itself.
    private var gap: Double { maisBase + supplierDebtTotal - assets }

    var body: some View {
        ScreenList("opening.root") {
            Section {
                CardBox {
                    MoneyLine(label: "أساسي الميس اللي دخل الخزنة", value: maisBase)
                    MoneyLine(label: "بضاعة اتاخدت بالآجل (مستحق للموردين)", value: supplierDebtTotal)
                    // the two figures the difference is measured against, added up on the screen:
                    // a man checking 12,585 − 600 by hand came out 100 short because the 100 that
                    // came into the drawer was netted without being shown
                    MoneyLine(label: "اللي دخل + الآجل (الطرف التاني)", value: maisBase + supplierDebtTotal)
                    MoneyLine(label: "إجمالي أصول البداية", value: assets, bold: true)
                    // and the subtraction itself, written out, so the figure can be checked
                    // against the two rows above instead of trusted
                    MoneyLine(label: abs(gap) < 0.5
                              ? "الخزنة ومعادلة التقفيل متطابقين"
                              : "في فرق (اللي دخل + الآجل − الأصول)",
                              value: abs(gap), tint: abs(gap) < 0.5 ? Theme.green : Theme.red,
                              bold: true)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                FieldRow(label: "الكاش اللي في الخزنة دلوقتي", text: $cash,
                         keyboard: .decimalPad, latin: true, placeholder: Theme.number(model.doc.cash0))
                    .listRowBackground(Theme.card)
                FieldRow(label: "غاز مرحّل — عدد الأنابيب", text: $gasCount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "غاز مرحّل — قيمته", text: $gas, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("حفظ الكاش والغاز") { Task { await saveCash() } }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(canFixOpening ? Theme.terra : Theme.muted)
                    .disabled(!canFixOpening)
                    .listRowBackground(Theme.card)
                if !canFixOpening {
                    Text(OpeningRules.reason(cash: parseNumber(cash), gap: gap, locked: openingLocked))
                        .font(.system(size: 11, weight: .semibold)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
                Text("ده الكاش اللي في الصندوق بس، من غير الفلوس اللي في إيد حد.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("١. الكاش")
            }

            Section {
                ForEach(Array(openingStock.enumerated()), id: \.offset) { index, row in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.n).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            Text("\(Theme.number(row.q)) \(row.u) × \(Theme.number(row.uv))")
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Spacer()
                        Text(Theme.number(row.q * row.uv))
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                        Button {
                            Task { await removeStock(index) }
                        } label: {
                            Image(systemName: "trash").font(.system(size: 12)).foregroundColor(Theme.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .listRowBackground(Theme.card)
                }
                TextLine(label: "قيمة البضاعة", value: Theme.number(stockValue) + " جنيه")
                    .listRowBackground(Theme.card)
                FieldRow(label: "الصنف", text: $item)
                    .listRowBackground(Theme.card)
                FieldRow(label: "الوحدة", text: $itemUnit, placeholder: "كيلو")
                    .listRowBackground(Theme.card)
                FieldRow(label: "الكمية", text: $itemQty, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "قيمة الوحدة", text: $itemValue, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة بضاعة") { Task { await addStock() } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("٢. بضاعة في المخزن (\(openingStock.count))")
            }

            Section {
                ForEach(Array(inHands.enumerated()), id: \.offset) { _, row in
                    TextLine(label: row.who, value: Theme.number(row.amount) + " جنيه")
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "الاسم", text: $person)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $personAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة") { Task { await addInHands() } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
                Text("فلوس كانت مع حد قبل البرنامج: مش استلام عهدة جديد ولا حركة في الخزنة.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } header: {
                Text("٣. فلوس في إيد ناس (\(inHands.count))")
            }

            Section {
                ForEach(Array(shortages.enumerated()), id: \.offset) { _, row in
                    TextLine(label: row.from, value: Theme.number(row.total) + " جنيه")
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "الاسم", text: $shortage)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $shortageAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "سببه", text: $shortageWhy)
                    .listRowBackground(Theme.card)
                Button("إضافة عجز") { Task { await addShortage() } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("٤. عجز موجود من قبل (\(shortages.count))")
            }

            Section {
                ForEach(Array(supplierDebts.enumerated()), id: \.offset) { index, row in
                    HStack {
                        Text(row.who).font(.system(size: 13)).foregroundColor(Theme.label)
                        Spacer()
                        Text(Theme.number(row.amount))
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                        Button {
                            Task { await removeDebt(index) }
                        } label: {
                            Image(systemName: "trash").font(.system(size: 12)).foregroundColor(Theme.red)
                        }
                        .buttonStyle(.plain)
                    }
                    .listRowBackground(Theme.card)
                }
                FieldRow(label: "اسم المورد", text: $supplier)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $supplierAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة دين مورد") { Task { await addDebt() } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("٥. ديون للموردين من قبل (\(supplierDebts.count))")
            }

            Section {
                ForEach(Array(officerDues.enumerated()), id: \.offset) { _, row in
                    TextLine(label: officerName(row.officer), value: Theme.number(row.amount) + " جنيه")
                        .listRowBackground(Theme.card)
                }
                if !model.doc.officers.isEmpty {
                    Picker("الضابط", selection: $officer) {
                        Text("اختار").tag("")
                        ForEach(model.doc.officers, id: \.id) { o in Text(o.name).tag(o.id) }
                    }
                    .pickerStyle(.menu)
                    .listRowBackground(Theme.card)
                    FieldRow(label: "المبلغ", text: $officerAmount, keyboard: .decimalPad, latin: true)
                        .listRowBackground(Theme.card)
                    Button("إضافة مبلغ على ضابط") { Task { await addOfficerDue() } }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                } else {
                    Text("ضيف الضباط الأول، وبعدها ترجع هنا.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
            } header: {
                Text("٦. فلوس على ضباط من قبل (\(officerDues.count))")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("رصيد البداية")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: load)
    }

    @State private var shortageAmount = ""

    /// The opening is fixed once, before the books move, and only when the drawer and the
    /// closing equation already agree — the web app's own rule.
    private var openingLocked: Bool {
        !model.doc.pays.isEmpty || !model.doc.buys.isEmpty || !model.doc.meals.isEmpty || model.doc.per > 0
    }

    private var canFixOpening: Bool {
        OpeningRules.canFix(cash: parseNumber(cash), gap: gap, locked: openingLocked)
    }

    /// His name, or a plain label: never the raw id, and never an empty space where a name goes.
    private func officerName(_ id: String) -> String {
        let name = model.doc.officers.first { $0.id == id }?.name ?? ""
        return name.isEmpty ? "ضابط مش في القايمة" : name
    }

    private func load() {
        guard cash.isEmpty else { return }
        cash = Theme.number(model.doc.cash0)
        let carried = model.doc.oldGas
        gasCount = Theme.number(carried.reduce(0.0) { $0 + $1.qty })
        gas = Theme.number(carried.reduce(0.0) { $0 + $1.qty * $1.unitValue })
    }

    private func saveCash() async {
        let cashValue = parseNumber(cash)
        let gasValue = parseNumber(gas)
        let gasCountValue = parseNumber(gasCount)
        _ = await model.writeDoc("رصيد البداية: كاش \(Theme.number(cashValue))") { doc in
            doc["cash0"] = (cashValue * 100).rounded() / 100
            // the gas carried in: how many cylinders and what the unit is worth, so the total
            // and the count both survive — a single row of quantity one lost the count
            let count = gasCountValue > 0 ? gasCountValue : (gasValue > 0 ? 1 : 0)
            let unitValue = count > 0 ? (gasValue / count * 100).rounded() / 100 : 0
            let gasRows: [[String: Any]] = count > 0 ? [["q": count, "uv": unitValue]] : []
            doc["ogas"] = gasRows
        }
    }

    private func addStock() async {
        let name = item.trimmingCharacters(in: .whitespaces)
        let qty = parseNumber(itemQty)
        guard !name.isEmpty, qty > 0 else { return }
        let unit = itemUnit.trimmingCharacters(in: .whitespaces)
        let value = parseNumber(itemValue)
        let ok = await model.writeDoc("رصيد البداية: بضاعة \(name)") { doc in
            var rows = doc["ost"] as? [[String: Any]] ?? []
            rows.append(["n": name, "u": unit, "q": qty, "uv": value, "d": DayText.today()])
            doc["ost"] = rows
        }
        if ok {
            item = ""
            itemUnit = ""
            itemQty = ""
            itemValue = ""
        }
    }

    private func removeStock(_ index: Int) async {
        _ = await model.writeDoc("رصيد البداية: حذف بضاعة") { doc in
            var rows = doc["ost"] as? [[String: Any]] ?? []
            if rows.indices.contains(index) { rows.remove(at: index) }
            doc["ost"] = rows
        }
    }

    private func addInHands() async {
        let name = person.trimmingCharacters(in: .whitespaces)
        let amount = parseNumber(personAmount)
        guard !name.isEmpty, amount > 0 else { return }
        let ok = await model.writeDoc("رصيد البداية: فلوس في إيد \(name)") { doc in
            var rows = doc["cl"] as? [[String: Any]] ?? []
            rows.append(["id": "c" + String(UUID().uuidString.prefix(8)), "k": "oadv", "who": name,
                         "a": amount, "d": DayText.today(), "p": doc["per"] ?? 0,
                         "by": "", "note": "من رصيد البداية"])
            doc["cl"] = rows
        }
        if ok {
            person = ""
            personAmount = ""
        }
    }

    private func addShortage() async {
        let name = shortage.trimmingCharacters(in: .whitespaces)
        let amount = parseNumber(shortageAmount)
        guard !name.isEmpty, amount > 0 else { return }
        let why = shortageWhy.trimmingCharacters(in: .whitespaces)
        let ok = await model.writeDoc("رصيد البداية: عجز \(name)") { doc in
            var rows = doc["short"] as? [[String: Any]] ?? []
            rows.append(["from": name, "kind": "cash", "total": amount, "pays": [], "got": [],
                         "reason": why, "op": true, "d": DayText.today()])
            doc["short"] = rows
        }
        if ok {
            shortage = ""
            shortageAmount = ""
            shortageWhy = ""
        }
    }

    private func addDebt() async {
        let name = supplier.trimmingCharacters(in: .whitespaces)
        let amount = parseNumber(supplierAmount)
        guard !name.isEmpty, amount > 0 else { return }
        let ok = await model.writeDoc("رصيد البداية: دين \(name)") { doc in
            var rows = doc["odebt"] as? [[String: Any]] ?? []
            rows.append(["who": name, "a": amount, "d": DayText.today()])
            doc["odebt"] = rows
        }
        if ok {
            supplier = ""
            supplierAmount = ""
        }
    }

    private func removeDebt(_ index: Int) async {
        _ = await model.writeDoc("رصيد البداية: حذف دين") { doc in
            var rows = doc["odebt"] as? [[String: Any]] ?? []
            if rows.indices.contains(index) { rows.remove(at: index) }
            doc["odebt"] = rows
        }
    }

    private func addOfficerDue() async {
        let amount = parseNumber(officerAmount)
        guard !officer.isEmpty, amount > 0 else { return }
        let ok = await model.writeDoc("رصيد البداية: على \(officerName(officer))") { doc in
            var rows = doc["odue"] as? [[String: Any]] ?? []
            rows.append(["o": officer, "a": amount, "d": DayText.today()])
            doc["odue"] = rows
        }
        if ok {
            officer = ""
            officerAmount = ""
        }
    }
}

/// When the opening may be fixed: once, before the books have moved, and only when the drawer
/// and the closing equation already agree. A negative opening is refused outright — the box
/// cannot start holding less than nothing.
enum OpeningRules {
    static func canFix(cash: Double, gap: Double, locked: Bool) -> Bool {
        !locked && cash >= 0 && abs(gap) < 0.5
    }

    static func reason(cash: Double, gap: Double, locked: Bool) -> String {
        if locked { return "البداية اتقفلت بعد أول حركة، والخانات للعرض بس." }
        if cash < 0 { return "الكاش ما ينفعش يبدأ بالسالب." }
        if abs(gap) >= 0.5 { return "الطرفين لسه مش متساويين بفرق \(Theme.number(abs(gap))) جنيه." }
        return ""
    }
}
