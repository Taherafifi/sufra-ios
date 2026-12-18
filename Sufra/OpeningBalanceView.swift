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

    /// The fields, in the order the draft keeps them. One list so restoring and saving them cannot
    /// drift apart from each other (١٠٣).
    private var fieldKeys: [String] {
        ["cash", "gas", "gasCount", "item", "itemUnit", "itemQty", "itemValue",
         "person", "personAmount", "supplier", "supplierAmount",
         "officer", "officerAmount", "shortage", "shortageWhy"]
    }

    /// What the fields hold right now, as the draft keeps it.
    private func snapshot() -> [String: String] {
        ["cash": cash, "gas": gas, "gasCount": gasCount,
         "item": item, "itemUnit": itemUnit, "itemQty": itemQty, "itemValue": itemValue,
         "person": person, "personAmount": personAmount,
         "supplier": supplier, "supplierAmount": supplierAmount,
         "officer": officer, "officerAmount": officerAmount,
         "shortage": shortage, "shortageWhy": shortageWhy]
    }

    /// Puts back what he typed before he left the screen. A draft with nothing in it leaves the
    /// screen reading the document, which is what an opening nobody has touched wants.
    private func restore() {
        let draft = model.openingDraft
        guard !draft.isEmpty else { return }
        for key in fieldKeys { apply(draft[key], to: key) }
    }

    private func keep() {
        var draft = OpeningDraft()
        for (key, value) in snapshot() { draft[key] = value }
        model.openingDraft = draft
    }

    private func apply(_ value: String, to key: String) {
        switch key {
        case "cash": cash = value
        case "gas": gas = value
        case "gasCount": gasCount = value
        case "item": item = value
        case "itemUnit": itemUnit = value
        case "itemQty": itemQty = value
        case "itemValue": itemValue = value
        case "person": person = value
        case "personAmount": personAmount = value
        case "supplier": supplier = value
        case "supplierAmount": supplierAmount = value
        case "officer": officer = value
        case "officerAmount": officerAmount = value
        case "shortage": shortage = value
        case "shortageWhy": shortageWhy = value
        default: break
        }
    }

    private var openingStock: [OpeningItem] { model.doc.opening }
    private var inHands: [Custody] { model.doc.custodies.filter { $0.kind == "oadv" } }
    private var supplierDebts: [SupplierDebt] { model.doc.supplierDebts }
    private var officerDues: [OfficerDue] { model.doc.officerDues }
    private var shortages: [Shortage] { model.doc.shortages }

    private var stockValue: Double {
        openingStock.reduce(0.0) { $0 + $1.q * $1.uv }
    }
    /// The screen keeps no sum of its own. Both sides and the difference are the closing card's, read
    /// from the one list of terms the card is built from: a second derivation of the same money is how
    /// a term ends up in one list and not the other, and the screen then reports a difference the books
    /// do not have. It used to hold its own `cash0 + stock + gas + hands + dues + shortages` against
    /// `depositsCash + supplier debt`, and the two lists drifted apart by exactly the terms one of them
    /// was missing.
    private var sides: BalanceSides { OpeningBanner.sides(model.doc) }
    private var gap: Double { sides.gap }

    var body: some View {
        ScreenList("opening.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: OpeningBalanceView
            if let err = model.error {
            Text(err)
            .font(.system(size: 13))
            .foregroundColor(Theme.red)
            .kitRow()
            }
            HeroCard {
                // اللوحة: تلات سطور — آخر تحديث، وإجمالي الموجود في الخزنة، واللي في الصندوق
                HStack {
                    Text("آخر تحديث").font(.system(size: 11.5)).foregroundColor(Theme.onPanel.opacity(0.85))
                    Spacer(minLength: 8)
                    Text(openingStamp).font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.onPanel)
                }
                HStack {
                    Text("إجمالي الموجود في الخزنة").font(.system(size: 11.5)).foregroundColor(Theme.onPanel.opacity(0.85))
                    Spacer(minLength: 8)
                    Text(Theme.number(sides.assetsTotal) + " جنيه")
                        .font(.system(size: 18, weight: .heavy)).foregroundColor(Theme.gold)
                        .environment(\.layoutDirection, .leftToRight)
                }
                HStack {
                    Text("في الصندوق").font(.system(size: 11.5)).foregroundColor(Theme.onPanel.opacity(0.85))
                    Spacer(minLength: 8)
                    Text(Theme.number(model.doc.cash0) + " جنيه")
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.onPanel)
                        .environment(\.layoutDirection, .leftToRight)
                }
                HStack(spacing: 6) {
                    Chip(abs(gap) < 0.5
                         ? "الطرفين متطابقين"
                         : "في فرق \(Theme.number(abs(gap)))",
                         tint: abs(gap) < 0.5 ? Theme.green : Theme.gold)
                    Spacer(minLength: 0)
                }
            }
            .kitRow()

            WhiteCard {
                Text("نفس أرقام كارت التقفيل. الطرف التاني = أساسي الميس اللي دخل الخزنة + رصيد مرحّل + ديون الموردين − هالك وتالف − ضيوف على الميس.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .kitRow()

            WhiteCard("١. الكاش") {
                LabeledField(label: "الكاش اللي في الخزنة دلوقتي", text: $cash,
                             placeholder: Theme.number(model.doc.cash0), keyboard: .decimalPad)
                // اللوحة: مبلغ مقدّم بعدد أيامه وقيمته، ونقدية آخر الشهر. المستند مابيحفظش
                // المبلغ المقدّم ولا أيامه، فالسطرين بيتطبعوا فاضيين ومش بيكتبوا حاجة
                AmountRow(label: "مبلغ مقدّم — عدد الأيام", figure: "—")
                AmountRow(label: "مبلغ مقدّم — القيمة", figure: "—")
                AmountRow(label: "نقدية آخر الشهر", figure: Theme.number(model.doc.cash0), unit: "جنيه")
                LabeledField(label: "غاز مرحّل — عدد الأنابيب", text: $gasCount, keyboard: .decimalPad)
                LabeledField(label: "غاز مرحّل — قيمته", text: $gas, keyboard: .decimalPad)
                PrimaryButton(title: "حفظ الكاش والغاز", enabled: canFixOpening) {
                    Task { await saveCash() }
                }
                if !canFixOpening {
                    Text(OpeningRules.reason(cash: parseNumber(cash), gap: gap, locked: openingLocked))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.red)
                }
                Text("ده الكاش اللي في الصندوق بس، من غير الفلوس اللي في إيد حد.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .kitRow()

            WhiteCard("٢. بضاعة في المخزن (\(openingStock.count))") {
                ForEach(Array(openingStock.enumerated()), id: \.offset) { index, row in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.n)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.label)
                            Text("\(Theme.number(row.q)) \(row.u) × \(Theme.number(row.uv))")
                                .font(.system(size: 11))
                                .foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        Spacer()
                        Text(Theme.number(row.q * row.uv))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                        Button {
                            Task { await removeStock(index) }
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
                AmountRow(label: "قيمة البضاعة", figure: Theme.number(stockValue), unit: "جنيه")
                LabeledField(label: "الصنف", text: $item)
                LabeledField(label: "الوحدة", text: $itemUnit, placeholder: "كيلو")
                LabeledField(label: "الكمية", text: $itemQty, keyboard: .decimalPad)
                LabeledField(label: "قيمة الوحدة", text: $itemValue, keyboard: .decimalPad)
                SecondaryButton(title: "إضافة بضاعة") { Task { await addStock() } }
                if let reason = stockGate {
                    Text(reason).font(.system(size: 11)).foregroundColor(Theme.muted)
                }
            }
            .kitRow()

            WhiteCard("٣. فلوس في إيد ناس (\(inHands.count))") {
                ForEach(Array(inHands.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: row.who, figure: Theme.number(row.amount), unit: "جنيه")
                }
                LabeledField(label: "الاسم", text: $person)
                LabeledField(label: "المبلغ", text: $personAmount, keyboard: .decimalPad)
                SecondaryButton(title: "إضافة") { Task { await addInHands() } }
                Text("فلوس كانت مع حد قبل البرنامج: مش استلام عهدة جديد ولا حركة في الخزنة.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .kitRow()

            WhiteCard("٤. عجز موجود من قبل (\(shortages.count))") {
                ForEach(Array(shortages.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: row.from, figure: Theme.number(row.total), unit: "جنيه")
                }
                LabeledField(label: "الاسم", text: $shortage)
                LabeledField(label: "المبلغ", text: $shortageAmount, keyboard: .decimalPad)
                LabeledField(label: "سببه", text: $shortageWhy)
                SecondaryButton(title: "إضافة عجز") { Task { await addShortage() } }
            }
            .kitRow()

            WhiteCard("٥. ديون للموردين من قبل (\(supplierDebts.count))") {
                ForEach(Array(supplierDebts.enumerated()), id: \.offset) { index, row in
                    HStack {
                        Text(row.who)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.label)
                        Spacer()
                        Text(Theme.number(row.amount))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.label)
                            .environment(\.layoutDirection, .leftToRight)
                        Button {
                            Task { await removeDebt(index) }
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
                LabeledField(label: "اسم المورد", text: $supplier)
                LabeledField(label: "المبلغ", text: $supplierAmount, keyboard: .decimalPad)
                SecondaryButton(title: "إضافة دين مورد") { Task { await addDebt() } }
            }
            .kitRow()

            WhiteCard("٦. فلوس على ضباط من قبل (\(officerDues.count))") {
                ForEach(Array(officerDues.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: officerName(row.officer), figure: Theme.number(row.amount),
                              unit: "جنيه")
                }
                if !model.doc.officers.isEmpty {
                    Picker("الضابط", selection: $officer) {
                        Text("اختار").tag("")
                        ForEach(model.doc.officers, id: \.id) { o in Text(o.name).tag(o.id) }
                    }
                    .pickerStyle(.menu)
                    LabeledField(label: "المبلغ", text: $officerAmount, keyboard: .decimalPad)
                    SecondaryButton(title: "إضافة فلوس على ضابط") { Task { await addOfficerDue() } }
                } else {
                    EmptyState(line: "ضيف الضباط الأول، وبعدها ترجع هنا.")
                }
            }
            .kitRow()

        }
        .navigationTitle("رصيد البداية")
        .navigationBarTitleDisplayMode(.inline)
        // the document fills the fields first, then the draft he typed puts his own numbers back
        .onAppear {
            load()
            restore()
        }
        // leaving the screen keeps what he typed instead of throwing it away (١٠٣)
        .onDisappear(perform: keep)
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
    /// آخر تحديث لرصيد البداية. المستند مابيحفظش وقت لتعديل الرصيد، فالسطر بيقول «—» بدل تاريخ
    /// مخترع.
    private var openingStamp: String { "—" }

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

    /// Why «إضافة بضاعة» cannot act, or nil when it can (١٦٦).
    private var stockGate: String? {
        if let reason = ActionReply.blocked([(item, "اكتب اسم الصنف.")]) { return reason }
        return ActionReply.blocked(amount: parseNumber(itemQty), reason: "الكمية لازم تكون أكبر من صفر.")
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

/// The opening screen's banner, read off the closing card instead of summed a second time. The stock
/// figure is the card's own — what the store holds now — and not the opening rows alone: one list of
/// terms is the whole point, and a stock figure of its own would put the second derivation back.
enum OpeningBanner {
    static func sides(_ doc: BattalionData) -> BalanceSides {
        BalanceEngine.sides(doc, stockValue: StockEngine.compute(doc).totalValue, counted: nil)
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
