import SwiftUI

/// بداية الحساب: open the books once, with named balances and two sides. Every entry has a
/// counterpart, and the Mays's equity is whatever is left over — it is the difference, not a
/// number anyone calculates by hand.
struct OpenBooksView: View {
    @EnvironmentObject var model: AppModel

    @State private var cash = ""
    @State private var stock = ""
    @State private var gas = ""
    @State private var custodyName = ""
    @State private var custodyAmount = ""
    @State private var shortageName = ""
    @State private var shortageAmount = ""
    @State private var supplierName = ""
    @State private var supplierAmount = ""
    @State private var confirmDemo = false

    private var books: [String: Any] { model.rawDoc["books"] as? [String: Any] ?? [:] }
    /// The journal reads `books.open`; the screen used to write `books.opened`, so a book it had
    /// just opened stayed closed to حركة جديدة. One key, read through BooksEngine so a book opened
    /// by an older build still counts as open.
    private var opened: Bool { BooksEngine.isOpen(model.rawDoc) }
    private var custody: [[String: Any]] { books["custody"] as? [[String: Any]] ?? [] }
    private var shortages: [[String: Any]] { books["shortage"] as? [[String: Any]] ?? [] }
    private var suppliers: [[String: Any]] { books["supplier"] as? [[String: Any]] ?? [] }

    private var exists: Double { parseNumber(cash) + parseNumber(stock) + parseNumber(gas) }
    private var onPeople: Double {
        custody.reduce(0.0) { $0 + ((($1["amount"] as? Double) ?? 0)) }
            + shortages.reduce(0.0) { $0 + ((($1["amount"] as? Double) ?? 0)) }
    }
    private var lost: Double { 0 }
    private var intoMays: Double { FinanceEngine.depositsCash(model.doc) }
    private var equity: Double { exists + onPeople + lost - intoMays }
    private var gap: Double { exists + onPeople + lost - intoMays }

    /// The card's two answers, worked out once so the card stays a plain layout.
    private var openedText: String { opened ? "الحساب مفتوح" : "لسه مفتحش" }
    /// The last line is not a verdict on the books, it is the amount still to be entered: on a
    /// fresh battalion nothing has an asset line yet, so the fee in the drawer shows here as a
    /// difference to account for rather than as a fault in a book nobody has written in.
    private var gapLabel: String {
        abs(gap) < 0.5 ? "الطرفين متساويين" : "فرق لسه محتاج بند أصول يقابله"
    }
    private var gapTint: Color { abs(gap) < 0.5 ? Theme.green : Theme.red }

    var body: some View {
        ScreenList("openbooks.root") {
            Section {
                CardBox {
                    TextLine(label: "الحالة", value: openedText)
                    MoneyLine(label: "موجود", value: exists)
                    MoneyLine(label: "على الناس", value: onPeople)
                    MoneyLine(label: "اللي دخل الميس", value: intoMays)
                    MoneyLine(label: "حق الميس (الفرق)", value: equity, bold: true)
                    MoneyLine(label: gapLabel, value: abs(gap), tint: gapTint, bold: true)
                }
                .listRowBackground(Theme.card)
            }

            Section {
                FieldRow(label: "كاش في الخزنة دلوقتي", text: $cash, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "بضاعة في المخزن (قيمتها)", text: $stock, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                FieldRow(label: "غاز في الأنبوبة (قيمته)", text: $gas, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
            } header: {
                Text("الموجود")
            }

            Section {
                ForEach(Array(custody.enumerated()), id: \.offset) { _, row in
                    TextLine(label: (row["name"] as? String) ?? "", value: Theme.number((row["amount"] as? Double) ?? 0))
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "عهدة مع", text: $custodyName)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $custodyAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة") { Task { await add("custody", name: custodyName, amount: custodyAmount) } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("عهدة مع مين")
            }

            Section {
                ForEach(Array(shortages.enumerated()), id: \.offset) { _, row in
                    TextLine(label: (row["name"] as? String) ?? "", value: Theme.number((row["amount"] as? Double) ?? 0))
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "عجز على", text: $shortageName)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $shortageAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة عجز") { Task { await add("shortage", name: shortageName, amount: shortageAmount) } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("عجز على مين")
            }

            Section {
                ForEach(Array(suppliers.enumerated()), id: \.offset) { _, row in
                    TextLine(label: (row["name"] as? String) ?? "", value: Theme.number((row["amount"] as? Double) ?? 0))
                        .listRowBackground(Theme.card)
                }
                FieldRow(label: "مدين لـ", text: $supplierName)
                    .listRowBackground(Theme.card)
                FieldRow(label: "المبلغ", text: $supplierAmount, keyboard: .decimalPad, latin: true)
                    .listRowBackground(Theme.card)
                Button("إضافة دين") { Task { await add("supplier", name: supplierName, amount: supplierAmount) } }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
            } header: {
                Text("مدين لمين")
            }

            Section {
                PrimaryButton(title: "افتح الحساب", enabled: !opened) { Task { await open() } }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                PrimaryButton(title: "افتح من صفر (مفيش أرصدة قديمة)", enabled: !opened) { Task { await openEmpty() } }
                    .listRowBackground(Theme.card)
                    .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 6, trailing: 12))
                Button(role: .destructive) {
                    confirmDemo = true
                } label: {
                    Text("املا شهر تجريبي (بيانات وهمية)").font(.system(size: 13, weight: .semibold))
                }
                .listRowBackground(Theme.card)
                .confirmationDialog("الشهر التجريبي بيتملى في نفس الشهر، وممكن تمسحه بعدها",
                                    isPresented: $confirmDemo, titleVisibility: .visible) {
                    Button("املا شهر تجريبي", role: .destructive) { Task { await fillDemo() } }
                    Button("إلغاء", role: .cancel) { }
                }
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("حق الميس مش رقم بتحسبه — هو الفرق بين الطرفين. لو الفرق مش صفر بيظهر هنا، ويتسجل مش يتفسر.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("بداية الحساب")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func add(_ key: String, name: String, amount: String) async {
        guard !name.isEmpty else { return }
        _ = await model.writeDoc("بداية الحساب: \(name)") { doc in
            var books = doc["books"] as? [String: Any] ?? [:]
            var rows = books[key] as? [[String: Any]] ?? []
            rows.append(["name": name, "amount": parseNumber(amount)])
            books[key] = rows
            doc["books"] = books
        }
        if key == "custody" { custodyName = ""; custodyAmount = "" }
        if key == "shortage" { shortageName = ""; shortageAmount = "" }
        if key == "supplier" { supplierName = ""; supplierAmount = "" }
    }

    private func open() async {
        _ = await model.writeDoc("فتح الحساب") { doc in
            var books = doc["books"] as? [String: Any] ?? [:]
            books["open"] = true
            books["cash"] = parseNumber(cash)
            books["stock"] = parseNumber(stock)
            books["gas"] = parseNumber(gas)
            books["equity"] = ((exists + onPeople - intoMays) * 100).rounded() / 100
            books["openedAt"] = Date().timeIntervalSince1970 * 1000
            doc["books"] = books
            doc["cash0"] = (parseNumber(cash) * 100).rounded() / 100
        }
    }

    private func openEmpty() async {
        _ = await model.writeDoc("فتح الحساب من صفر") { doc in
            var books = doc["books"] as? [String: Any] ?? [:]
            books["open"] = true
            books["cash"] = 0
            books["stock"] = 0
            books["gas"] = 0
            books["equity"] = 0
            books["openedAt"] = Date().timeIntervalSince1970 * 1000
            doc["books"] = books
        }
    }

    private func fillDemo() async {
        let day = model.today
        _ = await model.writeDoc("شهر تجريبي") { doc in
            doc["demo"] = true
            var meals = doc["meals"] as? [[String: Any]] ?? []
            meals.append(["id": "demo1", "date": day, "t": "l", "name": "وجبة تجريبية",
                          "total": 120, "eaters": [], "sub": false, "p": doc["per"] ?? 0])
            doc["meals"] = meals
        }
    }
}
