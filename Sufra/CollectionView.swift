import SwiftUI

/// التحصيل: collect from everyone at once. The officer's remaining balance is the ceiling,
/// «كامل» fills his box with it, and «املا الكل بالمتبقي» fills every box — the figures stay
/// editable before saving, because a man may pay part of it.
struct CollectionView: View {
    @EnvironmentObject var model: AppModel

    @State private var amounts: [String: String] = [:]
    @State private var receivedBy = "الخزنة"
    @State private var date = ""
    @State private var saved = 0.0
    @State private var savedCount = 0
    /// set before the first await, so a second tap on the same button cannot record the collection
    /// twice: it finds the flag up and returns
    @State private var busy = false

    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }
    /// what is still standing between him and the mess: his balance less the fee he already paid.
    /// Collecting on the gross balance filled the box of a man in credit and turned his 400 credit
    /// into a 50 debt when it was saved.
    private var totalDue: Double { accounts.rows.reduce(0.0) { $0 + max(0, $1.standing) } }
    private var typed: Double { amounts.values.reduce(0.0) { $0 + parseNumber($1) } }

    var body: some View {
        ScreenList("collection.root") {
            Section {
                CardBox {
                    MoneyLine(label: "إجمالي المتبقي على الضباط", value: totalDue, tint: Theme.red, bold: true)
                    MoneyLine(label: "إجمالي اللي هيتسجل", value: typed, tint: Theme.green)
                    MoneyLine(label: "المتبقي بعد التحصيل", value: max(0, totalDue - typed))
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if accounts.rows.isEmpty {
                    Text("ضيف الضباط الأول.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(accounts.rows, id: \.officerID) { row in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(row.name).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text(status(row))
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(row.standing > 0.005 ? Theme.red : Theme.muted)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            HStack(spacing: 8) {
                                TextField("0", text: binding(row.officerID))
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .environment(\.layoutDirection, .leftToRight)
                                    .frame(width: 110)
                                    .textFieldStyle(.roundedBorder)
                                Button("كامل") {
                                    amounts[row.officerID] = Theme.number(max(0, row.standing))
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.terra)
                                Spacer()
                            }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("الضباط")
            }

            Section {
                Button("املا الكل بالمتبقي") {
                    for row in accounts.rows where row.standing > 0.005 {
                        amounts[row.officerID] = Theme.number(row.standing)
                    }
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.terra)
                .listRowBackground(Theme.card)

                FieldRow(label: "الفلوس استلمها مين؟", text: $receivedBy)
                    .listRowBackground(Theme.card)
                FieldRow(label: "تاريخ التحصيل", text: $date, latin: true, placeholder: model.today)
                    .listRowBackground(Theme.card)

                PrimaryButton(title: "تسجيل التحصيل", enabled: typed > 0.005 && !busy) {
                    Task { await save() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            } header: {
                Text("التسجيل")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            if saved > 0.005 {
                Section {
                    Text("اتسجل ✓ — " + Theme.number(saved) + " جنيه من " + String(savedCount)
                         + " ضابط. الخزنة اتحركت بالمبلغ ده، والدفعات اتخصمت من سطورهم.")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.green)
                        .listRowBackground(Theme.card)
                }
            }

            Section {
                Text("الدفعة بتتخصم من حساب الضابط في سطره، فمفيش دفعة من غير ضابط. المبلغ اللي بتكتبه قابل للتعديل قبل الحفظ.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("التحصيل")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func binding(_ id: String) -> Binding<String> {
        Binding(get: { amounts[id] ?? "" }, set: { amounts[id] = $0 })
    }

    private func status(_ row: AccountRow) -> String {
        if abs(row.standing) < 0.5 { return "خالص" }
        return row.standing > 0 ? "عليه \(Theme.number(row.standing))" : "له \(Theme.number(-row.standing))"
    }

    private func save() async {
        let day = date.isEmpty ? model.today : date
        let receiver = receivedBy.isEmpty ? "الخزنة" : receivedBy
        let pairs = amounts.compactMap { key, value -> (String, Double)? in
            let amount = parseNumber(value)
            return amount > 0.005 ? (key, amount) : nil
        }
        guard !pairs.isEmpty, !busy else { return }
        busy = true
        defer { busy = false }
        saved = 0
        // one key for this collection: every row it writes carries it, so the same collection
        // cannot be written twice
        let batch = UUID().uuidString
        var lines: [String] = []
        for pair in pairs {
            let name = model.doc.officers.first { $0.id == pair.0 }?.name ?? pair.0
            lines.append("\(name) \(Theme.number(pair.1))")
        }
        let total = pairs.reduce(0.0) { $0 + $1.1 }
        // the same row a settle writes: with his name on it and the instant it was taken
        let named = pairs.map { pair in
            (id: pair.0, name: model.doc.officers.first { $0.id == pair.0 }?.name ?? "", amount: pair.1)
        }
        let ok = await model.writeDoc("تحصيل \(Theme.number(total)) جنيه من \(pairs.count) ضابط — استلمها \(receiver)") { doc in
            var pays = doc["pays"] as? [[String: Any]] ?? []
            for row in named {
                pays.append(SettleEngine.paymentRow(officerID: row.id, name: row.name,
                                                    amount: row.amount, date: day,
                                                    receivedBy: receiver,
                                                    id: "collect:" + batch + ":" + row.id))
            }
            doc["pays"] = pays
        }
        if ok {
            saved = total
            savedCount = pairs.count
            amounts = [:]
        }
    }
}
