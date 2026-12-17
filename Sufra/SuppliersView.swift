import SwiftUI

/// الموردين والعهد: what the Mays still owes each supplier, settling one, and the money
/// sitting in people's hands.
struct SuppliersView: View {
    @EnvironmentObject var model: AppModel

    @State private var paying: String?
    @State private var amount = ""
    @State private var date = ""
    @State private var openedSupplier: String?

    private var debts: [String: Double] { BalanceEngine.debts(model.doc) }
    private var owed: [(name: String, value: Double)] {
        debts.filter { $0.value > 0.005 }.map { ($0.key, $0.value) }.sorted { $0.value > $1.value }
    }
    private var total: Double { owed.reduce(0.0) { $0 + $1.value } }

    private var custody: [(name: String, value: Double)] {
        // every name a custody balance can land on, including the man who paid for a purchase out
        // of his own pocket: he has no custody row, so building the list from `cl` alone dropped
        // him off the card
        let names = BalanceEngine.custodyNames(model.doc)
        return names
            .map { ($0, BalanceEngine.custodyBalance(model.doc, $0)) }
            .filter { abs($0.1) > 0.005 }
            .sorted { $0.1 > $1.1 }
    }

    var body: some View {
        ScreenList("suppliers.root") {
            Section {
                CardBox {
                    MoneyLine(label: "إجمالي المستحق للموردين", value: total, tint: Theme.red, bold: true)
                    MoneyLine(label: "عهد مع المسؤولين",
                              value: custody.reduce(0.0) { $0 + $1.value })
                }
                .listRowBackground(Theme.card)
            }

            Section {
                if owed.isEmpty {
                    Text("مفيش مستحقات.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(owed, id: \.name) { item in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(item.name).font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Spacer()
                                Text(Theme.number(item.value))
                                    .font(.system(size: 14, weight: .semibold)).foregroundColor(Theme.red)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            if paying == item.name {
                                HStack(spacing: 8) {
                                    TextField("المبلغ", text: $amount)
                                        .keyboardType(.decimalPad)
                                        .textFieldStyle(.roundedBorder)
                                    Button("سداد") { Task { await settle(item.name) } }
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(Theme.onAction)
                                        .padding(.horizontal, 12).padding(.vertical, 7)
                                        .background(Theme.action).clipShape(Capsule())
                                    Button("إلغاء") { paying = nil }
                                        .font(.system(size: 12)).foregroundColor(Theme.muted)
                                }
                            } else {
                                Button("سداد") {
                                    paying = item.name
                                    amount = Theme.number(item.value)
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Theme.terra)
                            }
                        }
                        // the row is a total; the purchases behind it are a tap away. The «سداد»
                        // button keeps its own tap, and while a payment is being typed the row
                        // stays put so the field is not covered by a sheet.
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if paying == nil { openedSupplier = item.name }
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("موردين ليهم فلوس")
            }

            Section {
                if custody.isEmpty {
                    Text("مفيش مستحقات ولا عهد.").font(.system(size: 13)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                } else {
                    ForEach(custody, id: \.name) { item in
                        HStack {
                            Text(item.name).font(.system(size: 13)).foregroundColor(Theme.label)
                            Spacer()
                            Text(Theme.number(item.value))
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                                .environment(\.layoutDirection, .leftToRight)
                        }
                        .listRowBackground(Theme.card)
                    }
                }
            } header: {
                Text("العهد مع المسؤولين")
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("سداد المورد بيخرج من الخزنة وبينقص الدين. الدين = ديون افتتاحية + (إجمالي كل شراء − المدفوع) − السدادات.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .sheet(item: Binding(
            get: { openedSupplier.map { SupplierTarget(id: $0) } },
            set: { openedSupplier = $0?.id }
        )) { target in
            SupplierDetailView(name: target.id, doc: model.doc)
        }
        .navigationTitle("الموردين والعهد")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func settle(_ supplier: String) async {
        let value = parseNumber(amount)
        guard value > 0.005 else { return }
        // A payment bigger than the debt is refused. It leaves the debt negative, he drops off every
        // list that shows a debt, and the difference is money the drawer paid with nothing on any
        // screen pointing at it. An advance may be something he wants one day; it cannot be something
        // the app does quietly by default.
        let owed = BalanceEngine.debts(model.doc)[supplier] ?? 0
        if value > owed + 0.005 {
            model.error = "عليه " + Theme.number(max(0, owed)) + " جنيه بس لـ " + supplier
                + "، فمش هسدد " + Theme.number(value) + ". عدّل المبلغ."
            return
        }
        let day = date.isEmpty ? model.today : date
        // the row carries its own id, like every spend SpendEngine writes: the trash finds a row by
        // id, and an id-less row decoded to "" — so deleting one payment took the first id-less row
        // in the document instead, and a different supplier's debt moved
        let id = UUID().uuidString
        let ok = await model.writeDoc("سداد \(Theme.number(value)) جنيه لـ \(supplier)") { doc in
            var sp = doc["sp"] as? [[String: Any]] ?? []
            sp.append(SpendEngine.row(who: supplier, amount: value, date: day,
                                      period: doc["per"] as? Double ?? 0, id: id,
                                      at: Date().timeIntervalSince1970 * 1000))
            doc["sp"] = sp
        }
        if ok { paying = nil; amount = "" }
    }
}
