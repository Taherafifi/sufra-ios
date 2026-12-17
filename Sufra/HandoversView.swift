import SwiftUI

/// Handing the Mays from one officer to another (§7 التسليم), and handing over what is in
/// your hands to a person or back to the drawer (§27 تسليم ميس).
///
/// Both share one rule: the difference between what should be in his hand and what was
/// actually handed over has to be written down before saving, and it is recorded as a cash
/// shortage against the man who handed over.
enum HandoverEngine {

    struct Record: Identifiable {
        let id: String
        let from: String
        let to: String
        let date: String
        let note: String
        let expected: Double
        let given: Double
        let reason: String
        let kind: String

        var diff: Double { given - expected }
    }

    /// What should be in a man's hand.
    ///
    /// It is his custody balance and nothing else. A cash shortage standing against him is
    /// recorded as a custody advance in his name, so it is already inside that balance;
    /// adding it again would ask him to hand over the same forty pounds twice.
    static func cashInHand(_ doc: BattalionData, _ name: String) -> Double {
        // Nobody has a balance. An empty name would add up every row that carries no name —
        // the purchases paid straight from the drawer among them — and report a man who does
        // not exist as owing thousands. Nothing picked means nothing owed.
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return 0 }
        return BalanceEngine.custodyBalance(doc, name)
    }

    /// The cash shortage already inside his balance, for the screen to name rather than add.
    static func oldShortage(_ doc: BattalionData, _ name: String) -> Double {
        doc.custodies
            .filter { $0.who == name && $0.note.contains("عجز") }
            .reduce(0.0) { $0 + $1.amount }
    }

    static func rows(_ doc: BattalionData) -> [Record] {
        doc.handovers
            .map { row in
                Record(id: row.id.isEmpty ? UUID().uuidString : row.id,
                       from: row.from, to: row.to, date: row.d,
                       note: row.note, expected: row.expected, given: row.given,
                       reason: row.reason, kind: row.kind)
            }
            .sorted { $0.date > $1.date }
    }
}

/// §7 التسليم: the Mays changes hands.
struct HandoversView: View {
    @EnvironmentObject var model: AppModel

    @State private var from = ""
    @State private var to = ""
    @State private var date = ""
    @State private var note = ""
    @State private var given = ""
    @State private var reason = ""

    private var expected: Double { HandoverEngine.cashInHand(model.doc, from) }
    private var diff: Double { parseNumber(given) - expected }
    private var records: [HandoverEngine.Record] { HandoverEngine.rows(model.doc) }

    var body: some View {
        ScreenList("handovers.root") {
            Section {
                CardBox {
                    TextLine(label: "المسؤول الحالي", value: currentHolder)
                    if from.isEmpty {
                        Text("اختار المسلّم عشان يبان اللي في إيده.")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                    } else {
                        TextLine(label: "المفروض في إيده", value: Theme.number(expected))
                    }
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if model.doc.officers.count < 2 {
                    Text("لازم ضابطين على الأقل.").font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
                Picker("المسلِّم", selection: $from) {
                    Text("اختار").tag("")
                    ForEach(model.doc.officers, id: \.id) { o in Text(o.name).tag(o.name) }
                }
                .pickerStyle(.menu)
                .listRowBackground(Theme.card)
                Picker("المستلِم", selection: $to) {
                    Text("اختار").tag("")
                    ForEach(model.doc.officers.filter { $0.name != from }, id: \.id) { o in
                        Text(o.name).tag(o.name)
                    }
                }
                .pickerStyle(.menu)
                .listRowBackground(Theme.card)
                FieldRow(label: "التاريخ", text: $date, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                FieldRow(label: "ملاحظات التسليم", text: $note)
                    .listRowBackground(Theme.card)
                FieldRow(label: "اللي اتسلّم فعلاً (كاش)", text: $given, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                if !from.isEmpty && abs(diff) > 0.005 {
                    FieldRow(label: "سبب الفرق", text: $reason)
                        .listRowBackground(Theme.card)
                    HandoverDiffRow(diff: diff, from: from)
                        .listRowBackground(Theme.card)
                }
                PrimaryButton(title: "تسجيل التسليم وحفظ التقرير",
                              enabled: !from.isEmpty && !to.isEmpty && from != to
                                && (abs(diff) < 0.005 || !reason.trimmingCharacters(in: .whitespaces).isEmpty)) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            } header: {
                Text("تسليم جديد")
            }

            Section {
                if records.isEmpty {
                    Text("لسه مفيش تسليمات.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(records) { record in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(record.from) ← \(record.to)")
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            Text(HomeEngine.dayLabel(record.date) + " · اتسلّم "
                                 + Theme.number(record.given) + " من " + Theme.number(record.expected))
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                            if abs(record.diff) > 0.005 {
                                Text("فرق \(Theme.number(record.diff)) — \(record.reason)")
                                    .font(.system(size: 11)).foregroundColor(Theme.red)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("سجل التسليمات")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("التسليم")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var currentHolder: String {
        let last = records.first
        if let last, !last.to.isEmpty { return last.to }
        return "غير محدد"
    }

    private func save() async {
        let value = parseNumber(given)
        let day = date.isEmpty ? model.today : date
        let shortfall = max(0, expected - value)
        let reasonText = reason.trimmingCharacters(in: .whitespaces)
        let record: [String: Any] = [
            "id": "h" + String(UUID().uuidString.prefix(8)),
            "from": from, "to": to, "d": day, "note": note,
            "expected": (expected * 100).rounded() / 100,
            "given": (value * 100).rounded() / 100,
            "reason": reasonText, "kind": "officer"
        ]
        let ok = await model.writeDoc("تسليم الميس من \(from) إلى \(to) — اتسلّم \(Theme.number(value))"
                                      + (shortfall > 0.005 ? "، عجز \(Theme.number(shortfall))" : "")) { doc in
            var hand = doc["hand"] as? [[String: Any]] ?? []
            hand.append(record)
            doc["hand"] = hand
            if shortfall > 0.005 {
                var cl = doc["cl"] as? [[String: Any]] ?? []
                cl.append(["k": "adv", "who": from, "a": (shortfall * 100).rounded() / 100,
                           "d": day, "p": doc["per"] ?? 0, "sg": day, "note": "عجز تسليم — " + reasonText])
                doc["cl"] = cl
            }
            // the money changes hands in the book, not only in the report: a transfer between two
            // people moves the custody, and a hand-back to the drawer puts it back in the till
            let moved = (value * 100).rounded() / 100
            if moved > 0.005 {
                var cl = doc["cl"] as? [[String: Any]] ?? []
                var row: [String: Any] = ["id": UUID().uuidString, "a": moved, "d": day,
                                          "at": Date().timeIntervalSince1970 * 1000,
                                          "p": doc["per"] ?? 0, "sg": day,
                                          "note": "تسليم من " + from + " إلى " + to]
                if from == "الخزنة" {
                    row["k"] = "adv"
                    row["who"] = to
                } else if to == "الخزنة" {
                    row["k"] = "ret"
                    row["who"] = from
                } else {
                    row["k"] = "tr"
                    row["who"] = from
                    row["to"] = to
                }
                cl.append(row)
                doc["cl"] = cl
            }
        }
        if ok {
            from = ""; to = ""; note = ""; given = ""; reason = ""; date = ""
        }
    }
}

/// §27 تسليم ميس: what is in your hand goes to another person or back to the drawer, cash
/// and goods, with the reason for any difference.
struct CustodyHandoverView: View {
    @EnvironmentObject var model: AppModel

    @State private var from = ""
    @State private var to = "الخزنة"
    @State private var date = ""
    @State private var note = ""
    @State private var given = ""
    @State private var reason = ""

    private var expected: Double { HandoverEngine.cashInHand(model.doc, from) }
    private var diff: Double { parseNumber(given) - expected }
    private var records: [HandoverEngine.Record] {
        HandoverEngine.rows(model.doc).filter { $0.kind == "person" }
    }

    var body: some View {
        ScreenList("custodyhandover.root") {
            Section {
                Picker("المسلِّم", selection: $from) {
                    Text("اختار").tag("")
                    ForEach(model.doc.officers, id: \.id) { o in Text(o.name).tag(o.name) }
                }
                .pickerStyle(.menu)
                .listRowBackground(Theme.card)
                if !from.isEmpty {
                    MoneyLine(label: "المفروض في إيده", value: expected, bold: true)
                        .listRowBackground(Theme.card)
                    let old = HandoverEngine.oldShortage(model.doc, from)
                    if old > 0.005 {
                        Text("من ضمن اللي في إيده عجز كاش قديم \(Theme.number(old))")
                            .font(.system(size: 11)).foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                    }
                }
                FieldRow(label: "المستلِم", text: $to)
                    .listRowBackground(Theme.card)
                FieldRow(label: "التاريخ", text: $date, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                FieldRow(label: "اللي اتسلّم فعلاً", text: $given, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                if abs(diff) > 0.005 {
                    FieldRow(label: "سبب الفرق", text: $reason, placeholder: "مثال: مصروف نقدي مش مسجل")
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "ملاحظة", text: $note)
                    .listRowBackground(Theme.card)

                PrimaryButton(title: "تسجيل التسليم",
                              enabled: !from.isEmpty && !to.isEmpty && from != to
                                && (abs(diff) < 0.005 || !reason.trimmingCharacters(in: .whitespaces).isEmpty)) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            } header: {
                Text("تسليم من شخص")
            }

            Section {
                if records.isEmpty {
                    Text("لسه مفيش تسليمات.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(records) { record in
                        VStack(alignment: .leading, spacing: 3) {
                            Text("\(record.from) ← \(record.to)")
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                            Text(HomeEngine.dayLabel(record.date) + " · " + Theme.number(record.given))
                                .font(.system(size: 11)).foregroundColor(Theme.muted)
                            if abs(record.diff) > 0.005 {
                                Text("فرق \(Theme.number(record.diff)) — \(record.reason)")
                                    .font(.system(size: 11)).foregroundColor(Theme.red)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("السجل")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("تسليم ميس")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() async {
        let value = parseNumber(given)
        let day = date.isEmpty ? model.today : date
        let shortfall = max(0, expected - value)
        let reasonText = reason.trimmingCharacters(in: .whitespaces)
        let record: [String: Any] = [
            "id": "h" + String(UUID().uuidString.prefix(8)),
            "from": from, "to": to, "d": day, "note": note,
            "expected": (expected * 100).rounded() / 100,
            "given": (value * 100).rounded() / 100,
            "reason": reasonText, "kind": "person"
        ]
        let ok = await model.writeDoc("تسليم \(Theme.number(value)) من \(from) إلى \(to)"
                                      + (shortfall > 0.005 ? "، عجز \(Theme.number(shortfall))" : "")) { doc in
            var hand = doc["hand"] as? [[String: Any]] ?? []
            hand.append(record)
            doc["hand"] = hand
            // the custody leaves him and arrives at the receiver
            var cl = doc["cl"] as? [[String: Any]] ?? []
            cl.append(["k": "ret", "who": from, "a": (value * 100).rounded() / 100,
                       "d": day, "p": doc["per"] ?? 0, "note": "تسليم إلى " + to])
            if to != "الخزنة" && !to.isEmpty {
                cl.append(["k": "adv", "who": to, "a": (value * 100).rounded() / 100,
                           "d": day, "p": doc["per"] ?? 0, "note": "استلم من " + from])
            }
            if shortfall > 0.005 {
                cl.append(["k": "adv", "who": from, "a": (shortfall * 100).rounded() / 100,
                           "d": day, "p": doc["per"] ?? 0, "sg": day, "note": "عجز تسليم — " + reasonText])
            }
            doc["cl"] = cl
        }
        if ok { given = ""; reason = ""; note = ""; date = "" }
    }
}

/// The difference between what was handed over and what was expected, said plainly.
struct HandoverDiffRow: View {
    let diff: Double
    let from: String

    private var isShort: Bool { diff < 0 }
    private var who: String { from.isEmpty ? "المسلِّم" : from }
    private var line: String {
        if isShort {
            return "ناقص \(Theme.number(abs(diff))) جنيه — هيتسجل عجز على \(who)"
        }
        return "زيادة \(Theme.number(diff)) جنيه"
    }
    private var tint: Color { isShort ? Theme.red : Theme.green }

    var body: some View {
        Text(line)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(tint)
    }
}
