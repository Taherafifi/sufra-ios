import SwiftUI

/// حساب الأشخاص: one line per person with the four things that can be true of him —
/// money in his hands, goods short in the store, cash short from a handover, and his own
/// account — and one place to settle any of them.
struct PeopleView: View {
    @EnvironmentObject var model: AppModel

    @State private var settling: String?
    @State private var kind = "custody"
    @State private var amount = ""

    /// The rows come from the engine, keyed by who the man is (item 13): a name two officers share
    /// is refused there instead of being guessed onto one of them.
    private var people: [PeopleEngine.Person] { PeopleEngine.rows(model.doc) }

    /// What is owed to the mess and what it owes, added up once instead of inside the card.
    private var totalOwed: Double { people.reduce(0.0) { $0 + max(0, $1.total) } }
    private var totalDue: Double { people.reduce(0.0) { $0 + max(0, -$1.total) } }

    var body: some View {
        ScreenList("people.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: Person
            if let err = model.error {
            Text(err)
            .font(.system(size: 13))
            .foregroundColor(Theme.red)
            .kitRow()
            }
            HeroCard {
                HeroPair(firstCaption: "إجمالي اللي على الناس",
                         firstValue: Theme.number(totalOwed),
                         secondCaption: "إجمالي اللي ليهم",
                         secondValue: Theme.number(totalDue),
                         firstTint: Theme.red, secondTint: Theme.green)
            }
            .kitRow()

            WhiteCard("الأشخاص") {
                if people.isEmpty {
                    EmptyState(line: "مفيش أشخاص مسجلين.")
                } else {
                    ForEach(people) { person in
                        VStack(alignment: .leading, spacing: 8) {
                            KitRow(name: person.name,
                                   note: personNote(person),
                                   figure: personFigure(person),
                                   figureTint: personTint(person),
                                   divider: false)
                            if settling == person.id {
                                VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 8) {
                                    Picker("", selection: $kind) {
                                        Text("عهدة").tag("custody")
                                        Text("بضاعة").tag("goods")
                                        Text("عجز كاش").tag("cash")
                                    }
                                    .pickerStyle(.menu)
                                    .font(.system(size: 12))
                                    TextField("المبلغ", text: $amount)
                                        .keyboardType(.decimalPad)
                                        .textFieldStyle(.roundedBorder)
                                    Button("سدّد") { Task { await settle(person) } }
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(Theme.onAction)
                                        .padding(.horizontal, 12).padding(.vertical, 7)
                                        .background(Theme.action).clipShape(Capsule())
                                        .disabled(settleGate != nil)
                                        .opacity(settleGate == nil ? 1 : 0.5)
                                }
                                // a press with no amount says what it is waiting for (١٦٦)
                                if let reason = settleGate {
                                    Text(reason)
                                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                                }
                                NumberHint(sentence: NumberField.read(amount).typedRefusal("المبلغ"))
                                }
                            } else if !person.settled {
                                Button("سدّد") { settling = person.id; amount = "" }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                            }
                        }
                        .padding(.bottom, 8)
                    }
                }
            }
            .kitRow()


            Text("معاه = العهدة اللي استلمها − اللي رجّعه، والعجز الكاش داخل فيها لأنه مسجّل باسمه. بضاعة = نقص الجرد المسجل باسمه. حسابه = أكله ونثرياته ومرحّله − اللي دفعه.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .padding(.horizontal, 4)
                .kitRow()
        }
        .navigationTitle("حساب الأشخاص")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// What the amount box gives the settle (item 44): a figure bigger than zero, or the sentence
    /// that stops it. A blank box used to return silently and the press did nothing.
    private var amountTaken: NumberField.Taken { NumberField.read(amount).takePositive("المبلغ") }
    /// Why «سدّد» cannot act, or nil when it can (١٦٦) — the same sentence the write refuses with.
    /// الزرار مقفول والسطر تحته بيقول ناقص إيه (١٦٦). من غير مبلغ، `sentence` بترجع `nil` —
    /// فالدوسة كانت بتعدي وتنادي `settle` واللي بيقفله `figure` بـ`nil` وبيسيب `error` فاضي:
    /// زرار ساكت. السطر بقى بيقول المطلوب.
    private var settleGate: String? {
        if amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "اكتب المبلغ الأول."
        }
        return amountTaken.sentence
    }

    /// One person's row, worked out before the body so its expression carries no ternaries
    /// (row_check). The words are the same ones the row printed inline.
    private func personNote(_ person: PeopleEngine.Person) -> String {
        person.refusal.isEmpty
            ? "معاه \(Theme.number(person.custody)) · بضاعة \(Theme.number(person.goods)) · حسابه \(Theme.number(person.account))"
            : person.refusal
    }

    private func personFigure(_ person: PeopleEngine.Person) -> String {
        person.settled ? "مخالص" : Theme.number(person.total)
    }

    private func personTint(_ person: PeopleEngine.Person) -> Color {
        person.settled ? Theme.muted : Theme.red
    }

    private func settle(_ person: PeopleEngine.Person) async {
        guard let value = amountTaken.figure else {
            model.error = amountTaken.sentence ?? "اكتب المبلغ الأول."
            return
        }
        let kind = self.kind
        let period = model.rawDoc["per"] ?? 0
        // the list this settle writes is read whole first: a row that could not be read would be
        // dropped by the write, and a settle is money (item 77ب)
        var updates: [String: [[String: Any]]] = [:]
        switch kind {
        case "custody":
            guard var cl = model.writableRows("cl") else { model.refuseRowsWrite(); return }
            cl.append(["k": "ret", "who": person.name, "a": (value * 100).rounded() / 100,
                       "d": DayText.today(), "p": period])
            updates["cl"] = cl
        case "goods":
            guard var short = model.writableRows("short") else { model.refuseRowsWrite(); return }
            guard let index = short.firstIndex(where: { ($0["from"] as? String) == person.name })
            else { return }
            guard var pays = DocRows.writable(short[index]["pays"]) else {
                model.refuseRowsWrite()
                return
            }
            pays.append(["a": (value * 100).rounded() / 100, "p": period])
            short[index]["pays"] = pays
            updates["short"] = short
        default:
            guard var cl = model.writableRows("cl") else { model.refuseRowsWrite(); return }
            cl.append(["k": "ret", "who": person.name, "a": (value * 100).rounded() / 100,
                       "d": DayText.today(), "p": period, "note": "سداد عجز كاش"])
            updates["cl"] = cl
        }
        let ok = await model.writeDoc("سداد \(Theme.number(value)) جنيه من \(person.name) — \(kind == "custody" ? "عهدة" : kind == "goods" ? "بضاعة" : "عجز كاش")") { doc in
            for (key, rows) in updates { doc[key] = rows }
        }
        if ok { settling = nil; amount = "" }
    }
}
