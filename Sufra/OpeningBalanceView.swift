import SwiftUI

/// رصيد البداية: if the Mays was already running before the app, write down what actually
/// exists today — cash, stock, gas, money in people's hands, money on officers, supplier
/// debts, an old shortage — and the app starts from there. The drawer and the equation have
/// to agree before the opening can be fixed.

/// The rule for fixing the opening balance, kept out of the view so it can be tested.
enum OpeningRules {
    /// «مش هينفع أثبّت رصيد بداية بالسالب» — and the two sides have to agree before it is
    /// fixed at all.
    static func canFix(cash: Double, gap: Double, locked: Bool) -> Bool {
        !locked && cash >= 0 && abs(gap) < 0.5
    }
}

struct OpeningBalanceView: View {
    @EnvironmentObject var model: AppModel

    @State private var cash = ""
    @State private var gas = ""
    @State private var item = ""
    @State private var itemQty = ""
    @State private var itemValue = ""
    @State private var person = ""
    @State private var personAmount = ""
    @State private var supplier = ""
    @State private var supplierAmount = ""
    @State private var officer = ""
    @State private var officerAmount = ""
    @State private var shortage = ""
    @State private var shortageWhy = ""

    private var opening: [String: Any] { model.rawDoc["opening2"] as? [String: Any] ?? [:] }
    private var stock: [[String: Any]] { opening["stock"] as? [[String: Any]] ?? [] }
    private var people: [[String: Any]] { opening["people"] as? [[String: Any]] ?? [] }
    private var suppliers: [[String: Any]] { opening["suppliers"] as? [[String: Any]] ?? [] }
    private var officers: [[String: Any]] { opening["officers"] as? [[String: Any]] ?? [] }
    private var locked: Bool { (opening["locked"] as? Bool) ?? false }

    private func sum(_ rows: [[String: Any]], _ key: String) -> Double {
        rows.reduce(0.0) { $0 + ((($1[key] as? Double) ?? 0)) }
    }

    private var stockValue: Double {
        stock.reduce(0.0) { $0 + ((($1["qty"] as? Double) ?? 0) * (($1["value"] as? Double) ?? 0)) }
    }
    private var assets: Double {
        parseNumber(cash) + stockValue + parseNumber(gas) + sum(people, "amount")
            + sum(officers, "amount") + parseNumber(shortage) + sum(suppliers, "amount")
    }
    private var maisBase: Double { FinanceEngine.depositsCash(model.doc) }
    private var gap: Double { maisBase - assets }

    var body: some View {
        ScreenList("opening.root") {
            Section {
                CardBox {
                    TextLine(label: "الحالة", value: locked ? "البداية اتقفلت بعد أول حركة" : "لسه مفتوحة")
                    MoneyLine(label: "أساسي الميس اللي دخل الخزنة", value: maisBase)
                    MoneyLine(label: "إجمالي أصول البداية", value: assets, bold: true)
                    MoneyLine(label: abs(gap) < 0.5 ? "الخزنة ومعادلة التقفيل متطابقين" : "في فرق",
                              value: abs(gap), tint: abs(gap) < 0.5 ? Theme.green : Theme.red, bold: true)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                FieldRow(label: "١. الكاش اللي في الخزنة دلوقتي", text: $cash, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "٧. غاز مرحّل (قيمته)", text: $gas, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("الكاش والغاز")
            }

            Section {
                ForEach(Array(stock.enumerated()), id: \.offset) { _, row in
                    HStack {
                        Text((row["item"] as? String) ?? "").font(.system(size: 13))
                        Spacer()
                        Text("\(Theme.number((row["qty"] as? Double) ?? 0)) × \(Theme.number((row["value"] as? Double) ?? 0))")
                            .font(.system(size: 12)).foregroundColor(Theme.muted)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    .listRowBackground(Theme.card)
                }
                FieldRow(label: "صنف", text: $item)
                    .listRowBackground(Theme.card)
                FieldRow(label: "الكمية", text: $itemQty, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "قيمة الوحدة", text: $itemValue, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة بضاعة") { Task { await addStock() } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("٢. بضاعة في المخزن")
            }

            Section {
                ForEach(Array(people.enumerated()), id: \.offset) { _, row in
                    TextLine(label: (row["name"] as? String) ?? "", value: Theme.number((row["amount"] as? Double) ?? 0))
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "٣. فلوس في إيد (الاسم)", text: $person)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $personAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة") { Task { await addRow("people", name: person, amount: personAmount) } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("فلوس في إيد ناس")
            }

            Section {
                FieldRow(label: "٤. عجز موجود من قبل", text: $shortage, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "سببه", text: $shortageWhy)
                    .listRowBackground(Theme.card)
            } header: {
                Text("عجز قديم")
            }

            Section {
                ForEach(Array(suppliers.enumerated()), id: \.offset) { _, row in
                    TextLine(label: (row["name"] as? String) ?? "", value: Theme.number((row["amount"] as? Double) ?? 0))
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "٥. مورد", text: $supplier)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $supplierAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة دين مورد") { Task { await addRow("suppliers", name: supplier, amount: supplierAmount) } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("ديون موردين")
            }

            Section {
                ForEach(Array(officers.enumerated()), id: \.offset) { _, row in
                    TextLine(label: (row["name"] as? String) ?? "", value: Theme.number((row["amount"] as? Double) ?? 0))
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "٦. ضابط", text: $officer)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $officerAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة مبلغ على ضابط") { Task { await addRow("officers", name: officer, amount: officerAmount) } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("فلوس على ضباط من قبل")
            }

            Section {
                // a negative starting drawer is refused outright, the same rule the web
                // states in words: «مش هينفع أثبّت رصيد بداية بالسالب»
                PrimaryButton(title: "تثبيت رصيد البداية",
                              enabled: OpeningRules.canFix(cash: parseNumber(cash), gap: gap, locked: locked)) {
                    Task { await fix() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                if abs(gap) >= 0.5 {
                    Text("في فرق \(Theme.number(abs(gap))) جنيه بين الخزنة والمعادلة — لازم يوصل صفر.")
                        .font(.system(size: 11)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
                if parseNumber(cash) < 0 {
                    Text("مش هينفع أثبّت رصيد بداية بالسالب.")
                        .font(.system(size: 11)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }
        }
        .navigationTitle("رصيد البداية")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func addStock() async {
        let row: [String: Any] = ["item": item, "qty": parseNumber(itemQty), "value": parseNumber(itemValue)]
        guard !item.isEmpty else { return }
        _ = await model.writeDoc("رصيد بداية: بضاعة \(item)") { doc in
            var opening = doc["opening2"] as? [String: Any] ?? [:]
            var stock = opening["stock"] as? [[String: Any]] ?? []
            stock.append(row)
            opening["stock"] = stock
            doc["opening2"] = opening
        }
        item = ""; itemQty = ""; itemValue = ""
    }

    private func addRow(_ key: String, name: String, amount: String) async {
        guard !name.isEmpty else { return }
        let row: [String: Any] = ["name": name, "amount": parseNumber(amount)]
        _ = await model.writeDoc("رصيد بداية: \(name)") { doc in
            var opening = doc["opening2"] as? [String: Any] ?? [:]
            var rows = opening[key] as? [[String: Any]] ?? []
            rows.append(row)
            opening[key] = rows
            doc["opening2"] = opening
        }
        if key == "people" { person = ""; personAmount = "" }
        if key == "suppliers" { supplier = ""; supplierAmount = "" }
        if key == "officers" { officer = ""; officerAmount = "" }
    }

    private func fix() async {
        let cashValue = parseNumber(cash)
        guard cashValue >= 0 else { return }
        _ = await model.writeDoc("تثبيت رصيد البداية") { doc in
            var opening = doc["opening2"] as? [String: Any] ?? [:]
            opening["locked"] = true
            opening["cash"] = cashValue
            opening["gas"] = parseNumber(gas)
            opening["shortage"] = parseNumber(shortage)
            opening["shortageWhy"] = shortageWhy
            doc["opening2"] = opening
            doc["cash0"] = (cashValue * 100).rounded() / 100
        }
    }
}
