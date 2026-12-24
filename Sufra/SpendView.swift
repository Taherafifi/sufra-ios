import SwiftUI


struct SpendView: View {
    @EnvironmentObject var model: AppModel

    @State private var who = ""
    /// the name typed when the money went to someone who is not a supplier
    @State private var otherName = ""
    @State private var addingSupplier = false
    /// The name just written from «+ مورد جديد» on this visit. It has no debt yet, so the books do
    /// not offer it as a supplier — but the form is set to pay it, and a picker with nothing
    /// selected reads as the name not having saved at all.
    @State private var addedName = ""
    @State private var amount = ""
    /// the day the money left, picked rather than typed: a typed «١٢/٥» used to land in the
    /// ledger as a string the sort could not read
    @State private var date = Date()
    @State private var asking: Spend?

    private var rows: [Spend] {
        model.doc.spends.sorted { a, b in
            if a.d == b.d { return (a.at ?? 0) > (b.at ?? 0) }
            return a.d > b.d
        }
    }

    private var suppliers: [String] {
        SpendEngine.supplierNames(model.doc, archived: SupplierEngine.archived(model.rawDoc))
    }

    /// The picker's options. The stored list, plus the name written a moment ago while it is the
    /// one being paid: it lives for that visit only, because it drops out as soon as he picks
    /// somebody else or records the payment. What the books offer is unchanged.
    private var pickerNames: [String] {
        var names = suppliers
        if !addedName.isEmpty, addedName == who, !names.contains(addedName) {
            names.append(addedName)
        }
        return names
    }
    private var owed: [String: Double] { BalanceEngine.debts(model.doc) }
    /// What the amount box gives the expense (item 44): a figure bigger than zero, or the sentence
    /// that stops it. The press is closed while the box holds something that is not a figure.
    private var amountTaken: NumberField.Taken { NumberField.read(amount).takePositive("المبلغ") }

    private var canSave: Bool {
        guard let figure = amountTaken.figure else { return false }
        return SpendEngine.payProblem(supplier: payee, amount: figure) == nil
    }

    /// Who the money went to: a supplier with money still owed on him, or any other name typed
    /// by hand. The books take either one.
    private var payee: String {
        if who == SpendEngine.otherTag { return otherName.trimmingCharacters(in: .whitespaces) }
        return who.trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        ScreenList("spend.root") {
            // the reason a save or a delete was refused goes where the eye already is: «سجّل المصروف»
            // sits in the form above the list, and the same line at the bottom of a long list was a
            // button that did nothing as far as the man pressing it could tell
            if let err = model.error {
                KitSection {
                    Text(err).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                        .accessibilityIdentifier("spend.error")
                        .listRowBackground(Color.clear)
                }
            }

            KitSection("مصروف جديد") {
                FieldRow(label: "المبلغ", text: $amount, keyboard: .decimalPad, latin: true,
                         hint: NumberField.read(amount).typedRefusal("المبلغ"), digitsOnly: true)
                    .listRowBackground(Theme.card)
                Picker("اتدفع لمين", selection: $who) {
                    Text("اختار").tag("")
                    ForEach(pickerNames, id: \.self) { name in
                        Text(name + " — مستحق " + Theme.number(owed[name] ?? 0)).tag(name)
                    }
                    Text(SpendEngine.otherLabel).tag(SpendEngine.otherTag)
                }
                .listRowBackground(Theme.card)
                if pickerNames.isEmpty {
                    Text("مفيش موردين عليهم مستحقات. اختار «حد تاني» واكتب الاسم.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                }
                if who == SpendEngine.otherTag {
                    FieldRow(label: "اسم اللي استلم", text: $otherName)
                        .listRowBackground(Theme.card)
                }
                // the same alert the suppliers screen opens: one entry, one validation, one write
                Button("+ مورد جديد") {
                    addingSupplier = true
                }
                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                .listRowBackground(Theme.card)
                DatePicker("التاريخ", selection: $date, displayedComponents: .date)
                    .environment(\.locale, Locale(identifier: "ar_EG@numbers=latn"))
                    .accessibilityIdentifier("spend.date")
                    .listRowBackground(Theme.card)
                PrimaryButton(title: "سجّل المصروف", enabled: canSave) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }


            KitSection("المصاريف المسجلة") {
                if rows.isEmpty {
                    // اللوحة: دايرة متقطّعة والنص جواها، مش سطر رمادي
                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .stroke(Theme.hairline, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                                .frame(width: 52, height: 52)
                            Image(systemName: "doc.text")
                                .font(.system(size: 17))
                                .foregroundColor(Theme.muted.opacity(0.7))
                        }
                        Text("لسه مفيش مصاريف مسجلة.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Theme.label)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .listRowBackground(Theme.card)
                    .accessibilityIdentifier("spend.empty")
                } else {
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                        HStack {
                            Text(row.why.isEmpty ? row.who : row.why)
                                .font(.system(size: 13)).foregroundColor(Theme.label)
                            Spacer()
                            Text(HomeEngine.dayLabel(row.d))
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                            Text(Theme.number(row.amount))
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                                .environment(\.layoutDirection, .leftToRight)
                            Button {
                                asking = row
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 13))
                                    .foregroundColor(Theme.red)
                            }
                            .buttonStyle(.plain)
                            // the system names this button after the symbol («Delete»), not «trash»,
                            // so a test asking for a button called trash found none (run #40)
                            .accessibilityIdentifier("spend.delete")
                        }
                        .listRowBackground(Theme.card)
                        // contain: من غيرها الصف بيتسجل عنصر واحد باسمه، وأسماء اللي جواه
                        // (زرار الحذف) مابتبانش خالص — الران #243 قال spend.row.0=4
                        // وspend.delete=0 لكل الأنواع.
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("spend.row.\(index)")
                    }
                }
            }


            KitSection {
                Text("المصروف بيخرج من الخزنة على طول. لو اللي اتدفع له مورد بينقص دينه، ولو حد تاني (سباك، عامل، بتاع تلاجات) بيتسجل باسمه ومش بينقص دين حد. غاز مدفوع من غير أنبوبة يتسجل من هنا.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }

        }
        .navigationTitle("مصروف")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // open on today's Cairo day, read from the clock the moment the screen opens: a screen
            // that opened before midnight used to keep yesterday and write it
            if let stored = DayText.date(BooksTime.today()) { date = stored }
        }
        .newSupplierPrompt(isPresented: $addingSupplier) { added in
            // the name he just wrote is the one he means to pay, and the picker has to say so
            who = added
            addedName = added
        }
        .alert("تمسح السطر ده؟", isPresented: Binding(
            get: { asking != nil },
            set: { if !$0 { asking = nil } }
        )) {
            // the row is taken before the alert dismisses: the dismissal nils `asking`, and a
            // handler that read it afterwards found nothing and deleted nothing, with no error to
            // say so
            Button("امسح", role: .destructive) {
                let row = asking
                asking = nil
                if let row { Task { await remove(row) } }
            }
            Button("إلغاء", role: .cancel) { asking = nil }
        } message: {
            Text("السطر بيروح للسلة، وتقدر ترجّعه من هناك.")
        }
    }

    private func remove(_ row: Spend) async {
        asking = nil
        if let problem = SpendEngine.removeProblem(row) {
            model.error = problem
            return
        }
        if let problem = SpendEngine.deleteProblem(row, currentPeriod: model.doc.per) {
            model.error = problem
            return
        }
        let label = "سداد " + row.who + " " + Theme.number(row.amount)
        // unreadable list: refuse before writing (77ب); missing row: say so, and no log
        // line claims a delete that never happened
        guard SpendEngine.removed(model.rawDoc, id: row.id, label: label,
                                  at: Date().timeIntervalSince1970 * 1000) != nil else {
            model.refuseRowsWrite()
            return
        }
        var gone = false
        // بند ٢٥٨: نسخة على ستاك «تراجع» قبل المسح، زي حذف الوجبة.
        guard let snapshotted = UndoStack.push(model.rawDoc, label: label,
                                               at: Date().timeIntervalSince1970 * 1000) else {
            model.refuseRowsWrite()
            return
        }
        _ = await model.writeDoc("") { doc in
            doc = snapshotted
            let outcome = SpendEngine.removal(doc, id: row.id, label: label,
                                              at: Date().timeIntervalSince1970 * 1000)
            gone = outcome.removed
            doc["sp"] = outcome.doc["sp"] ?? doc["sp"] ?? []
            doc["trash"] = outcome.doc["trash"] ?? doc["trash"] ?? []
            if let line = SpendEngine.deletionLog(removed: outcome.removed, label: label) {
                // on the model: the view has no log of its own, and an unqualified call here did not
                // compile even though it read right
                model.appendLog(&doc, line)
            }
        }
        if !gone {
            model.error = "السطر مش موجود — يمكن حد مسحه قبلك. السجل مكتوب فيه حاجة؟ بص في السلة."
        }
    }

    private func save() async {
        guard let value = amountTaken.figure else { model.error = amountTaken.sentence; return }
        let name = payee
        if let problem = SpendEngine.payProblem(supplier: name, amount: value) {
            model.error = problem
            return
        }
        // the day and the period are written together: a day from a closed month would put the
        // money in a month it does not belong to
        if let problem = SpendDates.problem(date: DayText.day(date),
                                            periodStart: model.doc.perStart) {
            model.error = problem
            return
        }
        let row = SpendEngine.row(who: name, amount: value, date: DayText.day(date),
                                  period: model.doc.per,
                                  id: UUID().uuidString,
                                  at: (Date().timeIntervalSince1970 * 1000).rounded())
        let ok = await model.appendRow("sp", row: row,
                                       log: "مصروف \(Theme.number(value)) جنيه لـ \(name)")
        if ok {
            who = ""
            addedName = ""
            amount = ""
            if let today = DayText.date(BooksTime.today()) { date = today }
        }
    }
}
