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

struct SpendView: View {
    @EnvironmentObject var model: AppModel

    @State private var who = ""
    @State private var amount = ""
    @State private var date = ""

    private var rows: [Spend] {
        model.doc.spends.sorted { a, b in
            if a.d == b.d { return (a.at ?? 0) > (b.at ?? 0) }
            return a.d > b.d
        }
    }

    private var canSave: Bool {
        !who.trimmingCharacters(in: .whitespaces).isEmpty && parseNumber(amount) > 0.005
    }

    var body: some View {
        ScreenList("spend.root") {
            Section {
                FieldRow(label: "المبلغ", text: $amount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "اتدفع لمين", text: $who)
                    .listRowBackground(Theme.card)
                FieldRow(label: "التاريخ", text: $date, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)
                PrimaryButton(title: "سجّل المصروف", enabled: canSave) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            } header: {
                Text("مصروف جديد")
            }

            Section {
                if rows.isEmpty {
                    Text("لسه مفيش مصاريف مسجلة.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        HStack {
                            Text(row.who).font(.system(size: 13)).foregroundColor(Theme.label)
                            Spacer()
                            Text(row.d).font(.system(size: 11)).foregroundColor(Theme.muted)
                                .environment(\.layoutDirection, .leftToRight)
                            Text(Theme.number(row.amount))
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("المصاريف المسجلة")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("المصروف بيخرج من الخزنة على طول، ولو اللي اتدفع له مورد بينقص دينه. غاز مدفوع من غير أنبوبة يتسجل من هنا.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("مصروف")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func save() async {
        let value = parseNumber(amount)
        let name = who.trimmingCharacters(in: .whitespaces)
        guard value > 0.005, !name.isEmpty else { return }
        let typed = date.trimmingCharacters(in: .whitespaces)
        let day = typed.isEmpty ? model.today : typed
        let row = SpendEngine.row(who: name, amount: value, date: day,
                                  period: model.doc.per,
                                  id: UUID().uuidString,
                                  at: (Date().timeIntervalSince1970 * 1000).rounded())
        let ok = await model.writeDoc("مصروف \(Theme.number(value)) جنيه لـ \(name)") { doc in
            var sp = doc["sp"] as? [[String: Any]] ?? []
            sp.append(row)
            doc["sp"] = sp
        }
        if ok {
            who = ""
            amount = ""
            date = ""
        }
    }
}
