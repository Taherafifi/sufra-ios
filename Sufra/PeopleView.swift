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
                                   note: person.refusal.isEmpty
                                       ? "معاه \(Theme.number(person.custody)) · بضاعة \(Theme.number(person.goods)) · حسابه \(Theme.number(person.account))"
                                       : person.refusal,
                                   figure: person.settled ? "مخالص" : Theme.number(person.total),
                                   figureTint: person.settled ? Theme.muted : Theme.red,
                                   divider: false)
                            if settling == person.id {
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

            if let err = model.error {
                Text(err)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.red)
                    .kitRow()
            }

            Text("معاه = العهدة اللي استلمها − اللي رجّعه، والعجز الكاش داخل فيها لأنه مسجّل باسمه. بضاعة = نقص الجرد المسجل باسمه. حسابه = أكله ونثرياته ومرحّله − اللي دفعه.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .padding(.horizontal, 4)
                .kitRow()
        }
        .navigationTitle("حساب الأشخاص")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func settle(_ person: PeopleEngine.Person) async {
        let value = parseNumber(amount)
        guard value > 0.005 else { return }
        let kind = self.kind
        let ok = await model.writeDoc("سداد \(Theme.number(value)) جنيه من \(person.name) — \(kind == "custody" ? "عهدة" : kind == "goods" ? "بضاعة" : "عجز كاش")") { doc in
            switch kind {
            case "custody":
                var cl = doc["cl"] as? [[String: Any]] ?? []
                cl.append(["k": "ret", "who": person.name, "a": (value * 100).rounded() / 100,
                           "d": DayText.today(), "p": doc["per"] ?? 0])
                doc["cl"] = cl
            case "goods":
                var short = doc["short"] as? [[String: Any]] ?? []
                if let index = short.firstIndex(where: { ($0["from"] as? String) == person.name }) {
                    var pays = short[index]["pays"] as? [[String: Any]] ?? []
                    pays.append(["a": (value * 100).rounded() / 100, "p": doc["per"] ?? 0])
                    short[index]["pays"] = pays
                    doc["short"] = short
                }
            default:
                var cl = doc["cl"] as? [[String: Any]] ?? []
                cl.append(["k": "ret", "who": person.name, "a": (value * 100).rounded() / 100,
                           "d": DayText.today(), "p": doc["per"] ?? 0, "note": "سداد عجز كاش"])
                doc["cl"] = cl
            }
        }
        if ok { settling = nil; amount = "" }
    }
}
