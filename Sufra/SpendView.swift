import SwiftUI

/// مصروف: cash leaving the drawer to somebody, with nothing coming back in stock.
///
/// It appends to the same `sp` rows the web app's «مصروف نقدي» writes, with the same keys, so
/// the drawer, the supplier debts and the ledger read it the same way on both clients. A
/// payment to a supplier is this row too: the debt it reduces is worked out from `who`.
enum SpendEngine {

    /// The row itself. `id` and `at` are what the web writes and what the ledger sorts by.
    static func row(who: String, amount: Double, date: String, period: Double,
                    id: String, at: Double) -> [String: Any] {
        ["id": id,
         "who": who,
         "a": ((amount) * 100).rounded() / 100,
         "d": date,
         "p": period,
         "at": at]
    }
}

extension SpendEngine {

    /// The suppliers he can record a payment against: the names the books already carry, with
    /// money still owed on them — the web app's own list on its suppliers screen. A name with
    /// nothing owed is not offered, because paying it would be a payment against no debt. An
    /// archived supplier is not offered either: he is still owed what he is owed, and his history
    /// still reads, but he is not somebody the mess deals with any more.
    static func supplierNames(_ doc: BattalionData, archived: [String] = []) -> [String] {
        let hidden = Set(archived)
        return BalanceEngine.debts(doc)
            .filter { $0.value > 0.005 }
            .keys
            .filter { !hidden.contains($0) }
            .sorted()
    }

    /// The picker's last choice: anyone the books do not know. A spend against a name that is not
    /// a supplier is an ordinary drawer expense — it reduces no debt, which is how the web app
    /// records a payment to a plumber or a worker.
    static let otherTag = "__other__"
    static let otherLabel = "حد تاني (مش مورد)"

    /// Why a payment cannot be recorded against this name, or nil when it can.
    static func payProblem(supplier: String, amount: Double) -> String? {
        if supplier.trimmingCharacters(in: .whitespaces).isEmpty { return "اكتب اسم اللي اتدفع له" }
        if !(amount > 0.005) { return "اكتب المبلغ" }
        return nil
    }

    /// Why a spend cannot be deleted here, or nil when it can. A row from a closed period belongs
    /// to that month's record, and the web app refuses it the same way. A settle's own line is not a
    /// spend: it is the other half of a settle record, and deleting it here would leave the record
    /// paid with no money behind it.
    static func deleteProblem(_ spend: Spend, currentPeriod: Double) -> String? {
        if spend.k == "settle" {
            return "السطر ده سطر تصفية، مش مصروف. بيتشال من شاشة التصفية مع التصفية نفسها."
        }
        // a row with no period is not a closed month's row: it is a row the app cannot place, and
        // calling it «من فترة مقفولة» told him something about it that nobody knows
        if spend.per <= 0.005 {
            return "السطر ده مالوش فترة مسجّلة — عيب في السطر نفسه، ومينفعش يتمسح من هنا."
        }
        return spend.per == currentPeriod ? nil : "السطر ده من فترة مقفولة، ومينفعش يتمسح من هنا."
    }

    /// The document after the delete, and whether anything was actually taken out.
    ///
    /// `removed` answers the question the screen used to assume: the alert cleared the row it was
    /// asked about before the button ran, so the delete found nothing, wrote nothing, and the screen
    /// still said «تم». A delete that took nothing out has to be able to say so.
    static func removal(_ raw: [String: Any], id: String, label: String,
                        at millis: Double) -> (doc: [String: Any], removed: Bool) {
        guard let after = removed(raw, id: id, label: label, at: millis) else { return (raw, false) }
        let before = (raw["sp"] as? [[String: Any]])?.count ?? 0
        let now = (after["sp"] as? [[String: Any]])?.count ?? 0
        return (after, now < before)
    }

    /// Why a row cannot be deleted from here, or nil when it can. A row the document kept without an
    /// id cannot be named, and a delete that cannot name its row is a delete of somebody else's.
    static func removeProblem(_ row: Spend) -> String? {
        row.id.isEmpty
            ? "السطر ده مكتوب من غير رقم، فمينفعش يتمسح بالرقم: ممكن يتمسح سطر تاني مكانه. "
                + "لو لازم يتمسح، اعمله من الدفتر."
            : nil
    }

    /// The log line a delete writes, or nil when nothing was deleted: «حذف» over a row that is still
    /// there is a claim the books then have to live with.
    static func deletionLog(removed: Bool, label: String) -> String? {
        removed ? "حذف " + label : nil
    }

    /// The document with one spend taken out and kept in the trash, so it can be brought back —
    /// the web app's delSp.
    /// Nil when either list holds an entry nobody can read: a spend taken out of a list that
    /// cannot be read whole would take the unreadable row with it (item 77ب).
    static func removed(_ raw: [String: Any], id: String, label: String,
                        at millis: Double) -> [String: Any]? {
        var out = raw
        guard !id.isEmpty else { return out }
        guard var rows = DocRows.writable(out["sp"]),
              var trash = DocRows.writable(out["trash"]) else { return nil }
        guard let index = rows.firstIndex(where: { (($0["id"] as? String) ?? "") == id })
        else { return out }
        let row = rows.remove(at: index)
        out["sp"] = rows
        trash.append(["id": id, "kind": "spend", "label": label, "row": row, "at": millis])
        out["trash"] = trash
        return out
    }
}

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
                FieldRow(label: "المبلغ", text: $amount, keyboard: .decimalPad, latin: true, digitsOnly: true,
                         hint: NumberField.read(amount).typedRefusal("المبلغ"))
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
                    .environment(\.locale, Locale(identifier: "ar_EG"))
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
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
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
            // open on the day in the document, and on today when there is none
            if let stored = DayText.date(model.today) { date = stored }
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
        _ = await model.writeDoc("") { doc in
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
            if let today = DayText.date(model.today) { date = today }
        }
    }
}
