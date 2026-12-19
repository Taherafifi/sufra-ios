import SwiftUI

/// Handing the Mays from one officer to another (§7 التسليم), and handing over what is in
/// your hands to a person or back to the drawer (§27 تسليم ميس).
///
/// Both share one rule: the difference between what should be in his hand and what was
/// actually handed over has to be written down before saving. It is written down on the movement
/// itself, never as a second row: what he did not hand over is still in his hand, which is exactly
/// where the claim on him already sits, so a shortfall advance would charge him twice — once as
/// custody he never gave up and once as a shortage he owes.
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
        // the rows an older build wrote for a shortfall, and only those: they start with «عجز». A
        // movement row now carries the shortfall in its note too — «تسليم من … — اتسلَّم 60 من 100،
        // عجز 40» — and matching on the word alone counted the whole handover as an old shortage.
        doc.custodies
            .filter { $0.who == name && $0.note.hasPrefix("عجز") }
            .reduce(0.0) { $0 + $1.amount }
    }

    /// The custody rows for one handover. `given` is the money that actually moved; `expected` never
    /// reaches the book, because the difference is already his custody. He hands over 60 of 100 and
    /// is 40 short: his custody reads 40, not 80.
    static func movements(from: String, to: String, given: Double, day: String, period: Any,
                          shortfallNote: String = "") -> [[String: Any]] {
        let moved = (given * 100).rounded() / 100
        guard moved > 0.005 else { return [] }
        var note = "تسليم من " + from + " إلى " + to
        if !shortfallNote.isEmpty { note += " — " + shortfallNote }
        var row: [String: Any] = ["id": UUID().uuidString, "a": moved, "d": day,
                                  "at": (Date().timeIntervalSince1970 * 1000).rounded(),
                                  "p": period, "sg": day, "note": note]
        if from == "الخزنة" {
            row["k"] = "adv"
            row["who"] = to
        } else if to == "الخزنة" || to.isEmpty {
            row["k"] = "ret"
            row["who"] = from
        } else {
            row["k"] = "tr"
            row["who"] = from
            row["to"] = to
        }
        return [row]
    }

    /// The words the shortfall is written down with, on the movement and in the report: named, with
    /// both figures, so the reason is on the record without a row being invented for it.
    static func shortfallNote(expected: Double, given: Double, reason: String) -> String {
        let short = (max(0, expected - given) * 100).rounded() / 100
        var text = "اتسلّم " + NumberText.plain(given) + " من " + NumberText.plain(expected)
            + "، عجز " + NumberText.plain(short)
        let why = reason.trimmingCharacters(in: .whitespaces)
        if !why.isEmpty { text += " — " + why }
        return text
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
    @State private var picking = false
    @State private var note = ""
    @State private var given = ""
    @State private var reason = ""
    /// الاختيار الصريح: كاش ولا مسؤولية. مش بيتستنتج من الدور — بيتقال قبل الزرار.
    @State private var kind: HandoverTransfer.Kind = .cash
    @State private var confirmed = false

    private var expected: Double { HandoverEngine.cashInHand(model.doc, from) }
    private var diff: Double { parseNumber(given) - expected }
    private var records: [HandoverEngine.Record] { HandoverEngine.rows(model.doc) }

    /// المبلغ اللي بيتسلّم، مكتوب زي ما الشاشة بتكتب الفلوس. `nil` لو لسه ما اتكتبش: الجملة
    /// بتقول كده بدل ما تحسب المفروض وتحطّه كأنه اللي اتسلّم.
    private var amountText: String? {
        given.trimmingCharacters(in: .whitespaces).isEmpty ? nil : Theme.number(parseNumber(given))
    }

    /// The stored day, or today when nothing was picked yet.
    private var dayString: String { date.isEmpty ? model.today : date }

    /// The picker's own binding: a date in, the document's own string out.
    private var dayPick: Binding<Date> {
        Binding(get: { DayText.date(dayString) ?? Date() },
                set: { date = DayText.day($0) })
    }

    var body: some View {
        ScreenList("handovers.root") {
            KitSection {
                CardBox {
                    // اللوحة: أيقونة شخص في دايرة، والاسم، وحالة «غير محدد» كشارة كهرمانية
                    HStack(spacing: 10) {
                        ZStack {
                            Circle().fill(Theme.card2).frame(width: 34, height: 34)
                            Image(systemName: "person")
                                .font(.system(size: 15))
                                .foregroundColor(Theme.terra)
                        }
                        Text("المسؤول الحالي")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.label)
                        Spacer(minLength: 8)
                        Text(currentHolder)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Theme.gold.opacity(0.18)))
                    }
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


            KitSection("تسليم جديد") {
                if model.doc.officers.count < 2 {
                    Text("لازم ضابطين على الأقل.").font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
                // صاحب الكتيبة بس هو اللي بيشوف النوعين: النائب بيسلّم كاش، ومش بياخد اختيار مش من حقه.
                if model.member?.role == Authority.owner {
                    Picker("نوع التسليم", selection: $kind) {
                        ForEach(HandoverTransfer.Kind.allCases, id: \.self) { k in
                            Text(k.title).tag(k)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("handovers.kind")
                    .listRowBackground(Theme.card)
                }
                officerPick("المسلِّم", model.doc.officers.map(\.name), $from)
                officerPick("المستلِم", model.doc.officers.map(\.name).filter { $0 != from }, $to)
                // the day the Mays changes hands, printed the way every other date prints: the
                // ISO string stays in the document and never reaches the screen
                Button {
                    picking.toggle()
                } label: {
                    HStack {
                        Text("التاريخ")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.label)
                        Spacer()
                        Text(HomeEngine.dayLabel(dayString))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                            .environment(\.layoutDirection, .leftToRight)
                        Image(systemName: "calendar")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.muted)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("handovers.date")
                .listRowBackground(Theme.card)
                if picking {
                    DatePicker("التاريخ", selection: dayPick, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .environment(\.locale, Locale(identifier: "ar_EG"))
                        .listRowBackground(Theme.card)
                }
                LabeledField(label: "ملاحظات التسليم", text: $note)
                    .listRowBackground(Theme.card)
                LabeledField(label: "اللي اتسلّم فعلاً (كاش)", text: $given, keyboard: .decimalPad)
                    .listRowBackground(Theme.card)
                if !from.isEmpty && abs(diff) > 0.005 {
                    LabeledField(label: "سبب الفرق", text: $reason)
                        .listRowBackground(Theme.card)
                    HandoverDiffRow(diff: diff, from: from)
                        .listRowBackground(Theme.card)
                }
                // الجملة اللي بتتقال قبل أي حاجة: مين بياخد إيه، واللي داس بيبقى إيه
                if !to.isEmpty {
                    Text(HandoverTransfer.confirmText(for: kind, to: to, amount: amountText))
                        .font(.system(size: 11))
                        .foregroundColor(kind == .responsibility ? Theme.red : Theme.muted)
                        .accessibilityIdentifier("handovers.confirmText")
                        .listRowBackground(Theme.card)
                }
                if kind == .responsibility {
                    Toggle("أكدت إن المسؤولية هتتنقل", isOn: $confirmed)
                        .font(.system(size: 12))
                        .accessibilityIdentifier("handovers.confirm")
                        .listRowBackground(Theme.card)
                }
                PrimaryButton(title: kind == .responsibility ? "سلّم الميس والمسؤولية"
                                                             : "تسجيل التسليم وحفظ التقرير",
                              enabled: !from.isEmpty && !to.isEmpty && from != to
                                && (kind == .cash || confirmed)
                                && (abs(diff) < 0.005 || !reason.trimmingCharacters(in: .whitespaces).isEmpty)) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            }


            KitSection("سجل التسليمات") {
                if records.isEmpty {
                    // اللوحة: السجل الفاضي كارت بأيقونة ونصه في النص، بدل سطر وحيد
                    VStack(spacing: 8) {
                        ZStack {
                            Circle().fill(Theme.card2).frame(width: 40, height: 40)
                            Image(systemName: "tray")
                                .font(.system(size: 16))
                                .foregroundColor(Theme.terra)
                        }
                        Text("لسه مفيش تسليمات.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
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
            }


            if let err = model.error {
                KitSection {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }

            }
        }
        .navigationTitle("التسليم")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// اللوحة: «اختار» كبسولة عنابي مليانة، واللي اتختار بيبان جوه نفس الكبسولة.
    private func officerPick(_ title: String, _ names: [String], _ value: Binding<String>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(Theme.label)
            Spacer(minLength: 8)
            Menu {
                Button("اختار") { value.wrappedValue = "" }
                ForEach(names, id: \.self) { name in
                    Button(name) { value.wrappedValue = name }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(value.wrappedValue.isEmpty ? "اختار" : value.wrappedValue)
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.onAction)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Theme.action))
            }
        }
        .listRowBackground(Theme.card)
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
        // the owner's handover moves the responsibility too, in the same call as the money
        let ok = await model.handOverDoc(to: to, kind: kind,
            "تسليم الميس من \(from) إلى \(to) — اتسلّم \(Theme.number(value))"
                                      + (shortfall > 0.005 ? "، عجز \(Theme.number(shortfall))" : "")) { doc in
            var hand = doc["hand"] as? [[String: Any]] ?? []
            hand.append(record)
            doc["hand"] = hand
            // the money changes hands in the book, not only in the report: a transfer between two
            // people moves the custody, and a hand-back to the drawer puts it back in the till. The
            // shortfall is not written as a second advance — it is already his custody, as money he
            // still has to produce — so it goes on the movement's own note instead.
            var cl = doc["cl"] as? [[String: Any]] ?? []
            let shortNote = shortfall > 0.005
                ? HandoverEngine.shortfallNote(expected: expected, given: value, reason: reasonText)
                : ""
            cl.append(contentsOf: HandoverEngine.movements(from: from, to: to, given: value,
                                                           day: day, period: doc["per"] ?? 0,
                                                           shortfallNote: shortNote))
            doc["cl"] = cl
        }
        if ok {
            from = ""; to = ""; note = ""; given = ""; reason = ""; date = ""
            kind = .cash; confirmed = false
        }
    }
}

/// §27 تسليم ميس: what is in your hand goes to another person or back to the drawer, cash
/// and goods, with the reason for any difference.
///
/// **ده النوع التاني من التسليم، وما بينقلش مسؤولية أبدًا.** بيكتب المستند بس (`writeDoc`)، ومابيعدّيش
/// على `hand_over` — فمفيش تركيبة دور ومستلم تحوّله لنقل ملكية. القاعدة متغطية بتست في
/// `HandoverTransferTests`.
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
            KitSection("تسليم من شخص") {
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
            }


            KitSection("السجل") {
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
            }


            if let err = model.error {
                KitSection {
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
            // the custody leaves him and arrives at the receiver, for the money that actually moved.
            // The shortfall is not a second advance: it is what is left in his hand, which is where
            // the claim on him already sits.
            var cl = doc["cl"] as? [[String: Any]] ?? []
            let shortNote = shortfall > 0.005
                ? HandoverEngine.shortfallNote(expected: expected, given: value, reason: reasonText)
                : ""
            cl.append(contentsOf: HandoverEngine.movements(from: from, to: to, given: value,
                                                           day: day, period: doc["per"] ?? 0,
                                                           shortfallNote: shortNote))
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
