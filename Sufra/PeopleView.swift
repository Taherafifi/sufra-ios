import SwiftUI

/// حساب الأشخاص: one line per person with the four things that can be true of him —
/// money in his hands, goods short in the store, cash short from a handover, and his own
/// account — and one place to settle any of them.
struct PeopleView: View {
    @EnvironmentObject var model: AppModel

    @State private var settling: String?
    @State private var kind = "custody"
    @State private var amount = ""

    private struct Person: Identifiable {
        let id: String
        let custody: Double
        let goods: Double
        let cash: Double
        let account: Double

        var total: Double { custody + goods + cash + account }
        var settled: Bool { abs(total) < 0.5 }
    }

    private var people: [Person] {
        let accounts = BalanceEngine.accounts(model.doc)
        var names = Set<String>()
        for c in model.doc.custodies { names.insert(c.who); if !c.to.isEmpty { names.insert(c.to) } }
        for o in model.doc.officers { names.insert(o.name) }
        for s in model.doc.shortages { if !s.from.isEmpty { names.insert(s.from) } }

        return names.map { name in
            let officer = model.doc.officers.first { $0.name == name }
            let account = officer.flatMap { o in accounts.rows.first { $0.officerID == o.id }?.balance } ?? 0
            let goods = model.doc.shortages
                .filter { $0.from == name }
                .reduce(0.0) { $0 + BalanceEngine.shortageRemaining($1) }
            let cash = model.doc.custodies
                .filter { $0.who == name && $0.note.contains("عجز") }
                .reduce(0.0) { $0 + $1.amount }
            return Person(id: name,
                          custody: BalanceEngine.custodyBalance(model.doc, name),
                          goods: goods,
                          cash: cash,
                          account: account)
        }
        .sorted { $0.total > $1.total }
    }

    /// What is owed to the mess and what it owes, added up once instead of inside the card.
    private var totalOwed: Double { people.reduce(0.0) { $0 + max(0, $1.total) } }
    private var totalDue: Double { people.reduce(0.0) { $0 + max(0, -$1.total) } }

    var body: some View {
        ScreenList("people.root") {
            Section {
                CardBox {
                    MoneyLine(label: "إجمالي اللي على الناس",
                              value: totalOwed, tint: Theme.red, bold: true)
                    MoneyLine(label: "إجمالي اللي ليهم",
                              value: totalDue, tint: Theme.green)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if people.isEmpty {
                    Text("مفيش أشخاص مسجلين.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(people) { person in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(person.id).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text(person.settled ? "مخالص" : Theme.number(person.total))
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(person.settled ? Theme.muted : Theme.red)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            HStack(spacing: 12) {
                                Text("معاه \(Theme.number(person.custody))")
                                Text("بضاعة \(Theme.number(person.goods))")
                                Text("عجز \(Theme.number(person.cash))")
                                Text("حسابه \(Theme.number(person.account))")
                            }
                            .font(.system(size: 11))
                            .foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)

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
                                        .environment(\.layoutDirection, .leftToRight)
                                    Button("سدّد") { Task { await settle(person) } }
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12).padding(.vertical, 7)
                                        .background(Theme.terra).clipShape(Capsule())
                                }
                            } else if !person.settled {
                                Button("سدّد") { settling = person.id; amount = "" }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Theme.terra)
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("الأشخاص")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("معاه = العهدة اللي استلمها − اللي رجّعه. بضاعة = نقص الجرد المسجل باسمه. عجز كاش = فرق في تسليم قديم. حسابه = أكله ونثرياته ومرحّله − اللي دفعه.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("حساب الأشخاص")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func settle(_ person: Person) async {
        let value = parseNumber(amount)
        guard value > 0.005 else { return }
        let kind = self.kind
        let ok = await model.writeDoc("سداد \(Theme.number(value)) جنيه من \(person.id) — \(kind == "custody" ? "عهدة" : kind == "goods" ? "بضاعة" : "عجز كاش")") { doc in
            switch kind {
            case "custody":
                var cl = doc["cl"] as? [[String: Any]] ?? []
                cl.append(["k": "ret", "who": person.id, "a": (value * 100).rounded() / 100,
                           "d": DayText.today(), "p": doc["per"] ?? 0])
                doc["cl"] = cl
            case "goods":
                var short = doc["short"] as? [[String: Any]] ?? []
                if let index = short.firstIndex(where: { ($0["from"] as? String) == person.id }) {
                    var pays = short[index]["pays"] as? [[String: Any]] ?? []
                    pays.append(["a": (value * 100).rounded() / 100, "p": doc["per"] ?? 0])
                    short[index]["pays"] = pays
                    doc["short"] = short
                }
            default:
                var cl = doc["cl"] as? [[String: Any]] ?? []
                cl.append(["k": "ret", "who": person.id, "a": (value * 100).rounded() / 100,
                           "d": DayText.today(), "p": doc["per"] ?? 0, "note": "سداد عجز كاش"])
                doc["cl"] = cl
            }
        }
        if ok { settling = nil; amount = "" }
    }
}
