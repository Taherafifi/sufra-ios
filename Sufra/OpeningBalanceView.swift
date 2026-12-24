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

    /// حذف سطر من أول المدة بيشيل فلوس من الدفاتر، فبيسأل الأول ويقول الرقم
    @State private var askStock: Int?
    @State private var askDebt: Int?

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

            WhiteCard("1. الكاش") {
                LabeledField(label: "الكاش اللي في الخزنة دلوقتي", text: $cash,
                             placeholder: Theme.number(model.doc.cash0), keyboard: .decimalPad,
                             hint: NumberField.read(cash).typedRefusal("الكاش اللي في الخزنة"))
                // اللوحة: مبلغ مقدّم بعدد أيامه وقيمته، ونقدية آخر الشهر. المستند مابيحفظش
                // المبلغ المقدّم ولا أيامه، فالسطرين بيتطبعوا فاضيين ومش بيكتبوا حاجة
                AmountRow(label: "مبلغ مقدّم — عدد الأيام", figure: "—")
                AmountRow(label: "مبلغ مقدّم — القيمة", figure: "—")
                AmountRow(label: "نقدية آخر الشهر", figure: Theme.number(model.doc.cash0), unit: "جنيه")
                LabeledField(label: "غاز مرحّل — عدد الأنابيب", text: $gasCount, keyboard: .decimalPad,
                             hint: NumberField.read(gasCount).typedRefusal("غاز مرحّل — عدد الأنابيب"))
                LabeledField(label: "غاز مرحّل — قيمته", text: $gas, keyboard: .decimalPad,
                             hint: NumberField.read(gas).typedRefusal("غاز مرحّل — قيمته"))
                PrimaryButton(title: "حفظ الكاش والغاز", enabled: canFixOpening) {
                    Task { await saveCash() }
                }
                if !canFixOpening {
                    Text(cashGate)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.red)
                }
                Text("ده الكاش اللي في الصندوق بس، من غير الفلوس اللي في إيد حد.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .kitRow()

            WhiteCard("2. بضاعة في المخزن (\(openingStock.count))") {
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
                            askStock = index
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
                LabeledField(label: "الكمية", text: $itemQty, keyboard: .decimalPad,
                             hint: NumberField.read(itemQty).typedRefusal("الكمية", need: .count))
                LabeledField(label: "قيمة الوحدة", text: $itemValue, keyboard: .decimalPad,
                             hint: NumberField.read(itemValue).typedRefusal("قيمة الوحدة"))
                SecondaryButton(title: "إضافة بضاعة") { Task { await addStock() } }
                if let reason = stockGate {
                    Text(reason).font(.system(size: 11)).foregroundColor(Theme.muted)
                }
            }
            .kitRow()

            WhiteCard("3. فلوس في إيد ناس (\(inHands.count))") {
                ForEach(Array(inHands.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: row.who, figure: Theme.number(row.amount), unit: "جنيه")
                }
                LabeledField(label: "الاسم", text: $person)
                LabeledField(label: "المبلغ", text: $personAmount, keyboard: .decimalPad,
                             hint: NumberField.read(personAmount).typedRefusal("المبلغ"))
                SecondaryButton(title: "إضافة") { Task { await addInHands() } }
                Text("فلوس كانت مع حد قبل البرنامج: مش استلام عهدة جديد ولا حركة في الخزنة.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
            }
            .kitRow()

            WhiteCard("4. عجز موجود من قبل (\(shortages.count))") {
                ForEach(Array(shortages.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: row.from, figure: Theme.number(row.total), unit: "جنيه")
                }
                LabeledField(label: "الاسم", text: $shortage)
                LabeledField(label: "المبلغ", text: $shortageAmount, keyboard: .decimalPad,
                             hint: NumberField.read(shortageAmount).typedRefusal("المبلغ"))
                LabeledField(label: "سببه", text: $shortageWhy)
                SecondaryButton(title: "إضافة عجز") { Task { await addShortage() } }
            }
            .kitRow()

            WhiteCard("5. ديون للموردين من قبل (\(supplierDebts.count))") {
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
                            askDebt = index
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
                LabeledField(label: "اسم المورد", text: $supplier)
                LabeledField(label: "المبلغ", text: $supplierAmount, keyboard: .decimalPad,
                             hint: NumberField.read(supplierAmount).typedRefusal("المبلغ"))
                SecondaryButton(title: "إضافة دين مورد") { Task { await addDebt() } }
            }
            .kitRow()

            WhiteCard("6. فلوس على ضباط من قبل (\(officerDues.count))") {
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
                    LabeledField(label: "المبلغ", text: $officerAmount, keyboard: .decimalPad,
                                 hint: NumberField.read(officerAmount).typedRefusal("المبلغ"))
                    SecondaryButton(title: "إضافة فلوس على ضابط") { Task { await addOfficerDue() } }
                } else {
                    EmptyState(line: "ضيف الضباط الأول، وبعدها ترجع هنا.")
                }
            }
            .kitRow()

        }
        .navigationTitle("رصيد البداية")
        .navigationBarTitleDisplayMode(.inline)
        .alert("تشيل السطر ده؟", isPresented: Binding(
            get: { askStock != nil },
            set: { if !$0 { askStock = nil } }
        )) {
            // the row is carried by the button itself: the alert clears the state as it closes, so a
            // button that read it afterwards would find nothing and do nothing
            if let index = askStock {
                Button("امسح", role: .destructive) {
                    Task { await removeStock(index) }
                }
            }
            Button("إلغاء", role: .cancel) { askStock = nil }
        } message: {
            Text(stockMessage)
        }
        .alert("تشيل الدين ده؟", isPresented: Binding(
            get: { askDebt != nil },
            set: { if !$0 { askDebt = nil } }
        )) {
            if let index = askDebt {
                Button("امسح", role: .destructive) {
                    Task { await removeDebt(index) }
                }
            }
            Button("إلغاء", role: .cancel) { askDebt = nil }
        } message: {
            Text(debtMessage)
        }
        .onAppear(perform: load)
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
        guard let cashValue = NumberField.read(cash).value else { return false }
        return OpeningRules.canFix(cash: cashValue, gap: gap, locked: openingLocked)
    }

    /// سبب إن «حفظ الكاش والغاز» مقفول: الخانة اللي مش رقم بتتسمّى الأول، والقيمة المقروءة
    /// بتفسّر باقي الأسباب. مفيش «مفيش = صفر» في النص.
    private var cashGate: String {
        let figure = NumberField.read(cash)
        if let why = figure.refusal("الكاش") { return why }
        return OpeningRules.reason(cash: figure.value ?? 0, gap: gap, locked: openingLocked)
    }

    /// His name, or a plain label: never the raw id, and never an empty space where a name goes.
    /// آخر تحديث لرصيد البداية. المستند مابيحفظش وقت لتعديل الرصيد، فالسطر بيقول «—» بدل تاريخ
    /// مخترع.
    private var openingStamp: String { "—" }

    private func officerName(_ id: String) -> String {
        let name = model.doc.officers.first { $0.id == id }?.name ?? ""
        return name.isEmpty ? "ضابط مش في القايمة" : name
    }

    // The nine boxes this screen writes, each read once (item 44). A blank box is a figure in the
    // two gas boxes (a man may carry no gas in) and a refusal everywhere else.
    private var cashTaken: NumberField.Taken { NumberField.read(cash).take("الكاش اللي في الخزنة", .figure) }
    private var gasTaken: NumberField.Taken { NumberField.read(gas).take("غاز مرحّل — قيمته", .optional) }
    private var gasCountTaken: NumberField.Taken { NumberField.read(gasCount).take("غاز مرحّل — عدد الأنابيب", .optional) }
    private var itemQtyTaken: NumberField.Taken { NumberField.read(itemQty).take("الكمية", .count) }
    private var itemValueTaken: NumberField.Taken { NumberField.read(itemValue).take("قيمة الوحدة", .figure) }
    private var personAmountTaken: NumberField.Taken { NumberField.read(personAmount).takePositive("المبلغ") }
    private var shortageAmountTaken: NumberField.Taken { NumberField.read(shortageAmount).takePositive("المبلغ") }
    private var supplierAmountTaken: NumberField.Taken { NumberField.read(supplierAmount).takePositive("المبلغ") }
    private var officerAmountTaken: NumberField.Taken { NumberField.read(officerAmount).takePositive("المبلغ") }

    private func load() {
        guard cash.isEmpty else { return }
        cash = Theme.number(model.doc.cash0)
        let carried = model.doc.oldGas
        gasCount = Theme.number(carried.reduce(0.0) { $0 + $1.qty })
        gas = Theme.number(carried.reduce(0.0) { $0 + $1.qty * $1.unitValue })
    }

    private func saveCash() async {
        guard let cashValue = cashTaken.figure else { model.error = cashTaken.sentence; return }
        if let why = gasTaken.sentence ?? gasCountTaken.sentence { model.error = why; return }
        let gasValue = gasTaken.figure ?? 0
        let gasCountValue = gasCountTaken.figure ?? 0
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
        // الكمية بالقارئ الواحد: الفاضي والمش مفهوم والسالب كل واحد ليه جملته.
        return NumberField.read(itemQty).takePositive("كمية الصنف").sentence
    }

    private func addStock() async {
        let name = item.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { model.error = "اكتب اسم الصنف الأول."; return }
        guard let qty = itemQtyTaken.figure else { model.error = itemQtyTaken.sentence; return }
        let unit = itemUnit.trimmingCharacters(in: .whitespaces)
        guard let value = itemValueTaken.figure else { model.error = itemValueTaken.sentence; return }
        let ok = await model.appendRow("ost",
                                       row: ["n": name, "u": unit, "q": qty, "uv": value,
                                             "d": DayText.today()],
                                       log: "رصيد البداية: بضاعة \(name)")
        if ok {
            item = ""
            itemUnit = ""
            itemQty = ""
            itemValue = ""
        }
    }

    private var stockMessage: String {
        guard let index = askStock else { return "" }
        let rows = model.rawDoc["ost"] as? [[String: Any]] ?? []
        guard rows.indices.contains(index) else { return "" }
        let row = rows[index]
        return OpeningEngine.removeStockConfirmation(name: (row["n"] as? String) ?? "",
                                                     qty: (row["q"] as? Double) ?? 0,
                                                     value: (row["uv"] as? Double) ?? 0)
    }

    private var debtMessage: String {
        guard let index = askDebt else { return "" }
        let rows = model.rawDoc["odebt"] as? [[String: Any]] ?? []
        guard rows.indices.contains(index) else { return "" }
        let row = rows[index]
        return OpeningEngine.removeDebtConfirmation(who: (row["who"] as? String) ?? "",
                                                    amount: (row["a"] as? Double) ?? 0)
    }

    private func removeStock(_ index: Int) async {
        guard var rows = model.writableRows("ost") else { model.refuseRowsWrite(); return }
        if rows.indices.contains(index) { rows.remove(at: index) }
        // بند ٢٥٨: الحذف بيسجّل نسخة على ستاك «تراجع» قبل ما يكتب.
        guard let snapshotted = UndoStack.push(model.rawDoc, label: "رصيد البداية: حذف بضاعة",
                                               at: Date().timeIntervalSince1970 * 1000) else {
            model.refuseRowsWrite()
            return
        }
        _ = await model.writeDoc("رصيد البداية: حذف بضاعة") { doc in
            doc = snapshotted
            doc["ost"] = rows
        }
    }

    private func addInHands() async {
        let name = person.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { model.error = "اكتب الاسم الأول."; return }
        guard let amount = personAmountTaken.figure else { model.error = personAmountTaken.sentence; return }
        let ok = await model.appendRow("cl",
                                       row: ["id": "c" + String(UUID().uuidString.prefix(8)),
                                             "k": "oadv", "who": name, "a": amount,
                                             "d": DayText.today(),
                                             "p": model.rawDoc["per"] ?? 0,
                                             "by": "", "note": "من رصيد البداية"],
                                       log: "رصيد البداية: فلوس في إيد \(name)")
        if ok {
            person = ""
            personAmount = ""
        }
    }

    private func addShortage() async {
        let name = shortage.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { model.error = "اكتب الاسم الأول."; return }
        guard let amount = shortageAmountTaken.figure else { model.error = shortageAmountTaken.sentence; return }
        let why = shortageWhy.trimmingCharacters(in: .whitespaces)
        // the officer's id next to his name, so a rename does not move the shortage off him
        let ok = await model.appendRow("short",
                                       row: ["from": name,
                                             "oid": BalanceEngine.officerID(for: name, in: model.doc),
                                             "kind": "cash", "total": amount, "pays": [], "got": [],
                                             "reason": why, "op": true, "d": DayText.today()],
                                       log: "رصيد البداية: عجز \(name)")
        if ok {
            shortage = ""
            shortageAmount = ""
            shortageWhy = ""
        }
    }

    private func addDebt() async {
        let name = supplier.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { model.error = "اكتب اسم المورد الأول."; return }
        guard let amount = supplierAmountTaken.figure else { model.error = supplierAmountTaken.sentence; return }
        let ok = await model.appendRow("odebt",
                                       row: ["who": name, "a": amount, "d": DayText.today()],
                                       log: "رصيد البداية: دين \(name)")
        if ok {
            supplier = ""
            supplierAmount = ""
        }
    }

    private func removeDebt(_ index: Int) async {
        guard var rows = model.writableRows("odebt") else { model.refuseRowsWrite(); return }
        if rows.indices.contains(index) { rows.remove(at: index) }
        // بند ٢٥٨: نسخة على ستاك «تراجع» قبل المسح.
        guard let snapshotted = UndoStack.push(model.rawDoc, label: "رصيد البداية: حذف دين",
                                               at: Date().timeIntervalSince1970 * 1000) else {
            model.refuseRowsWrite()
            return
        }
        _ = await model.writeDoc("رصيد البداية: حذف دين") { doc in
            doc = snapshotted
            doc["odebt"] = rows
        }
    }

    private func addOfficerDue() async {
        guard !officer.isEmpty else { model.error = "اختار الضابط الأول."; return }
        guard let amount = officerAmountTaken.figure else { model.error = officerAmountTaken.sentence; return }
        let ok = await model.appendRow("odue",
                                       row: ["o": officer, "a": amount, "d": DayText.today()],
                                       log: "رصيد البداية: على \(officerName(officer))")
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

