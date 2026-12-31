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
    /// القسم الخامس في اللوحة: فلوس على ضباط من قبل، بتتكتب في نفس مكان «رصيد البداية»
    @State private var dueOfficer = ""
    @State private var dueAmount = ""
    @State private var confirmDemo = false
    /// فتح الحساب نهائي: الاتنين بيسألوا الأول، وبيقولوا الأرقام اللي هتتكتب
    @State private var confirmOpen = false
    @State private var confirmOpenEmpty = false
    /// D4: الرقم الغلط بعد الفتح بيتصحح من شيت، مش بالكتابة في خانة مقفولة
    @State private var correcting = false

    /// The journal reads `books.open`; the screen used to write `books.opened`, so a book it had
    /// just opened stayed closed to حركة جديدة. One key, read through BooksEngine so a book opened
    /// by an older build still counts as open.
    private var opened: Bool { BooksEngine.isOpen(model.rawDoc) }
    /// القوايم التلاتة دي بتتكتب في **جذر** المستند، مش جوّه `books`: `OpeningEngine.added`
    /// (سطور ١٠٣–١١٦) و`OpeningBalanceView` بيكتبوا في `cl` (بـ`k == "oadv"`) و`short` (بـ`op`)
    /// و`odebt`، و`SupplierEngine` و`BalanceEngine` بيقروا من هناك. الشاشة كانت بتقرا
    /// `books.custody` / `books.shortage` / `books.supplier` — مفاتيح محدش بيكتب فيها — فالكروت
    /// التلاتة فضلت فاضية، والفرق ما شافش لا عهد ولا عجز ولا ديون موردين (د30a7de نقل الكتابة
    /// وساب القراءة على المفاتيح القديمة).
    private var custody: [[String: Any]] {
        DocRows.read(model.rawDoc, "cl").rows.filter { ($0["k"] as? String) == "oadv" }
    }
    private var shortages: [[String: Any]] {
        DocRows.read(model.rawDoc, "short").rows.filter { ($0["op"] as? Bool) == true }
    }
    private var suppliers: [[String: Any]] { DocRows.read(model.rawDoc, "odebt").rows }

    /// الخانات التلاتة بالقارئ الواحد: الفاضي صفر (مفيش رصيد قديم)، والمش مفهوم مالهوش قيمة،
    /// فالحساب ما يفتحش على أصفار مخترعة.
    private var openingFigures: (cash: Double, stock: Double, gas: Double)? {
        func figure(_ text: String) -> Double? {
            switch NumberField.read(text) {
            case .blank: return 0
            case .number(let n): return n
            case .unreadable: return nil
            }
        }
        guard let c = figure(cash), let s = figure(stock), let g = figure(gas) else { return nil }
        return (c, s, g)
    }
    private var exists: Double {
        guard let figures = openingFigures else { return 0 }
        return figures.cash + figures.stock + figures.gas
    }
    /// جملة تأكيد الفتح، من نفس القيم المقروءة.
    private var openConfirmationLine: String {
        guard let figures = openingFigures else { return "" }
        return OpeningEngine.openConfirmation(cash: figures.cash, stock: figures.stock,
                                              gas: figures.gas, equity: equity)
    }
    /// نفس صفوف الكروت اللي فوق بالظبط: `cl` بيحمل `a`، و`short` بيحمل `total`.
    private var onPeople: Double {
        custody.reduce(0.0) { $0 + ((($1["a"] as? Double) ?? 0)) }
            + shortages.reduce(0.0) { $0 + ((($1["total"] as? Double) ?? 0)) }
    }
    private var lost: Double { 0 }
    private var intoMays: Double { FinanceEngine.depositsCash(model.doc) }
    /// اللي على الميس للموردين، من كارت «مدين لمين» اللي على الشاشة دي نفسها.
    private var supplierDebt: Double {
        suppliers.reduce(0.0) { $0 + ((($1["a"] as? Double) ?? 0)) }
    }
    /// الطرفين بيتساووا لما الدين اللي للموردين يتخصم: البضاعة اللي على الحساب عليها دين بيقابلها.
    private var equity: Double {
        OpeningMath.gap(exists: exists, onPeople: onPeople, lost: lost,
                        intoMays: intoMays, supplierDebt: supplierDebt)
    }
    private var gap: Double { equity }

    /// The card's two answers, worked out once so the card stays a plain layout.
    private var openedText: String { opened ? "الحساب مفتوح" : "لسه مفتحش" }
    /// The last line is not a verdict on the books, it is the amount still to be entered: on a
    /// fresh battalion nothing has an asset line yet, so the fee in the drawer shows here as a
    /// difference to account for rather than as a fault in a book nobody has written in.
    private var gapLabel: String {
        abs(gap) < 0.5 ? "الطرفين متساويين" : "يا بند أصول ناقص، يا دين لمورد ما اتسجلش"
    }
    private var gapTint: Color { abs(gap) < 0.5 ? Theme.green : Theme.red }

    var body: some View {
        ScreenList("openbooks.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: OpenBooksView
            if let err = model.error {
            Text(err)
            .font(.system(size: 13))
            .foregroundColor(Theme.red)
            .kitRow()
            }
            HeroCard {
                HStack(spacing: 6) {
                    Chip(openedText, tint: opened ? Theme.green : Theme.gold)
                    Spacer(minLength: 0)
                }
                // اللوحة: الحالة فوق، وبعدها سطور مسمّاة كل واحد جنب رقمه، وآخرهم «صافي» بلون دهبي
                heroRow("موجود", Theme.number(exists))
                heroRow("على الناس", Theme.number(onPeople))
                heroRow("اللي دخل الميس", Theme.number(intoMays))
                heroRow("صافي", Theme.number(equity), gold: true)
                // الرقم ظاهر على الكارت، مش مستخبي في جملة: اللي بيفتح الحساب لازم يشوف الفرق
                // كام قبل ما يقرر، والتست بيقراه من هنا (`books.gapFigure`).
                if abs(gap) >= 0.5 {
                    Text("فرق لسه " + Theme.number(abs(gap)) + " جنيه")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.onPanel)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("books.gapFigure")
                }
                Text(gapLabel)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.onPanel.opacity(0.85))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .kitRow()

            WhiteCard("الموجود") {
                Group {
                    LabeledField(label: "كاش في الخزنة دلوقتي", text: $cash, keyboard: .decimalPad, id: "books.cash",
                                 hint: NumberField.read(cash).typedRefusal("كاش في الخزنة"))
                    LabeledField(label: "بضاعة في المخزن (قيمتها)", text: $stock, keyboard: .decimalPad, id: "books.stock",
                                 hint: NumberField.read(stock).typedRefusal("بضاعة في المخزن"))
                    LabeledField(label: "غاز في الأنبوبة (قيمته)", text: $gas, keyboard: .decimalPad, id: "books.gas",
                                 hint: NumberField.read(gas).typedRefusal("غاز في الأنبوبة"))
                }
                // بعد الفتح الزرار اللي بيحفظها («افتح الحساب») بيتقفل، فكانت الخانات بتفضل قابلة
                // للكتابة وتوعد بحفظ مش هيحصل (٢٠٤)
                .disabled(opened)
                if opened {
                    Text("مقفولة بعد الفتح — الأرصدة الافتتاحية بتتعدل بتسوية، مش من هنا.")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("books.lockedNote")
                    // D4: الجملة دي كانت بتقول «بتتعدل بتسوية» ومفيش حاجة تتدوس. الزرار ده هو التسوية
                    SecondaryButton(title: OpeningCorrection.text("books.correctButton")) {
                        correcting = true
                    }
                    .accessibilityIdentifier("books.correctButton")
                }
            }
            .kitRow()

            WhiteCard("عهدة مع مين") {
                ForEach(Array(custody.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: (row["who"] as? String) ?? "",
                              figure: Theme.number((row["a"] as? Double) ?? 0), unit: "جنيه")
                }
                LabeledField(label: "عهدة مع", text: $custodyName, id: "books.custodyName")
                LabeledField(label: "المبلغ", text: $custodyAmount, keyboard: .decimalPad, id: "books.custodyAmount",
                             hint: NumberField.read(custodyAmount).typedRefusal("العهدة"))
                SecondaryButton(title: "إضافة") {
                    Task { await add("custody", name: custodyName, amount: custodyAmount) }
                }
                if let reason = ActionReply.blocked([(custodyName, "اكتب اسم اللي معاه العهدة.")]) {
                    Text(reason).font(.system(size: 11)).foregroundColor(Theme.muted)
                }
            }
            .kitRow()

            WhiteCard("عجز على مين") {
                ForEach(Array(shortages.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: (row["from"] as? String) ?? "",
                              figure: Theme.number((row["total"] as? Double) ?? 0), unit: "جنيه")
                }
                LabeledField(label: "عجز على", text: $shortageName, id: "books.shortName")
                LabeledField(label: "المبلغ", text: $shortageAmount, keyboard: .decimalPad, id: "books.shortAmount",
                             hint: NumberField.read(shortageAmount).typedRefusal("العجز"))
                SecondaryButton(title: "إضافة عجز") {
                    Task { await add("shortage", name: shortageName, amount: shortageAmount) }
                }
                if let reason = ActionReply.blocked([(shortageName, "اكتب العجز على مين.")]) {
                    Text(reason).font(.system(size: 11)).foregroundColor(Theme.muted)
                }
            }
            .kitRow()

            WhiteCard("مدين لمين") {
                ForEach(Array(suppliers.enumerated()), id: \.offset) { _, row in
                    AmountRow(label: (row["who"] as? String) ?? "",
                              figure: Theme.number((row["a"] as? Double) ?? 0), unit: "جنيه")
                }
                LabeledField(label: "مدين لـ", text: $supplierName, id: "books.supplierName")
                LabeledField(label: "المبلغ", text: $supplierAmount, keyboard: .decimalPad, id: "books.supplierAmount",
                             hint: NumberField.read(supplierAmount).typedRefusal("المبلغ"))
                SecondaryButton(title: "إضافة دين") {
                    Task { await add("supplier", name: supplierName, amount: supplierAmount) }
                }
                if let reason = ActionReply.blocked([(supplierName, "اكتب مدين لمين.")]) {
                    Text(reason).font(.system(size: 11)).foregroundColor(Theme.muted)
                }
            }
            .kitRow()

            WhiteCard("فلوس على ضباط من قبل") {
                // نفس المكان اللي «رصيد البداية» بيكتب فيه (odue): الحساب بيفتح برصيد كل ضابط
                ForEach(model.doc.officerDues, id: \.officer) { row in
                    AmountRow(label: officerName(row.officer), figure: Theme.number(row.amount))
                }
                if !model.doc.officers.isEmpty {
                    Picker("الضابط", selection: $dueOfficer) {
                        Text("اختار").tag("")
                        ForEach(model.doc.officers, id: \.id) { o in Text(o.name).tag(o.id) }
                    }
                    .pickerStyle(.menu)
                    LabeledField(label: "المبلغ", text: $dueAmount, keyboard: .decimalPad, id: "books.officerAmount",
                                 hint: NumberField.read(dueAmount).typedRefusal("المبلغ"))
                    SecondaryButton(title: "إضافة فلوس على ضابط") {
                        Task { await addOfficerDue() }
                    }
                } else {
                    Text("ضيف الضباط الأول.")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.muted)
                }
            }
            .kitRow()

            WhiteCard {
                // اللوحة: «افتح الحساب» هو الزرار الأساسي الوحيد، والاتنين التانيين أهدى بنفس نصوصهم.
                PrimaryButton(title: "افتح الحساب", enabled: !opened && openingFigures != nil) { confirmOpen = true }
                    .confirmationDialog("افتح الحساب؟", isPresented: $confirmOpen, titleVisibility: .visible) {
                        Button("افتح الحساب", role: .destructive) { Task { await open() } }
                        Button("إلغاء", role: .cancel) { }
                    } message: {
                        Text(openConfirmationLine)
                    }
                SecondaryButton(title: "افتح من صفر (مفيش أرصدة قديمة)", enabled: !opened) {
                    confirmOpenEmpty = true
                }
                .confirmationDialog("افتح الحساب من صفر؟", isPresented: $confirmOpenEmpty, titleVisibility: .visible) {
                    Button("افتح من صفر", role: .destructive) { Task { await openEmpty() } }
                    Button("إلغاء", role: .cancel) { }
                } message: {
                    Text(OpeningEngine.openEmptyConfirmation())
                }
                Button {
                    confirmDemo = true
                } label: {
                    Text("املا شهر تجريبي (بيانات وهمية)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.red)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .confirmationDialog("الشهر التجريبي بيتملى في نفس الشهر، وممكن تمسحه بعدها",
                                    isPresented: $confirmDemo, titleVisibility: .visible) {
                    Button("املا شهر تجريبي", role: .destructive) { Task { await fillDemo() } }
                    Button("إلغاء", role: .cancel) { }
                }
            }
            .kitRow()


            Text("حق الميس مش رقم بتحسبه — هو الفرق بين الطرفين. لو الفرق مش صفر بيظهر هنا، ويتسجل مش يتفسر.")
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .padding(.horizontal, 4)
                .kitRow()
        }
        .navigationTitle("بداية الحساب")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $correcting) {
            OpeningCorrectionSheet()
        }
    }

    // The five boxes this screen writes, read once (item 44). The three opening figures have to be
    // written: «فتح الحساب من صفر» is its own button for a book that opens on nothing.
    private var cashTaken: NumberField.Taken { NumberField.read(cash).take("كاش في الخزنة", .figure) }
    private var stockTaken: NumberField.Taken { NumberField.read(stock).take("بضاعة في المخزن", .figure) }
    private var gasTaken: NumberField.Taken { NumberField.read(gas).take("غاز في الأنبوبة", .figure) }
    private var dueTaken: NumberField.Taken { NumberField.read(dueAmount).takePositive("المبلغ") }

    private func officerName(_ id: String) -> String {
        let name = model.doc.officers.first { $0.id == id }?.name ?? ""
        return name.isEmpty ? "ضابط مش في القايمة" : name
    }

    /// فلوس على ضابط من قبل: نفس حقل odue اللي «رصيد البداية» بيكتب فيه
    private func addOfficerDue() async {
        guard !dueOfficer.isEmpty else { model.error = "اختار الضابط الأول."; return }
        guard let amount = dueTaken.figure else { model.error = dueTaken.sentence; return }
        let ok = await model.appendRow("odue",
                                       row: ["o": dueOfficer, "a": amount, "d": DayText.today()],
                                       log: "بداية الحساب: على \(officerName(dueOfficer))")
        if ok {
            dueOfficer = ""
            dueAmount = ""
        }
    }

    /// سطر في هيرو «بداية الحساب»: الاسم على اليمين والرقم على الشمال، والسطر الأخير دهبي.
    private func heroRow(_ label: String, _ value: String, gold: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5))
                .foregroundColor(Theme.onPanel.opacity(0.85))
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: gold ? 16 : 13, weight: .semibold))
                .foregroundColor(gold ? Theme.gold : Theme.onPanel)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private func add(_ key: String, name: String, amount: String) async {
        guard !name.isEmpty else { model.error = "اكتب الاسم الأول."; return }
        // the label the officer sees on the card he is filling (item 44)
        let label = key == "custody" ? "العهدة" : (key == "shortage" ? "العجز" : "المبلغ")
        let taken = NumberField.read(amount).take(label, .figure)
        guard let figure = taken.figure else { model.error = taken.sentence; return }
        // into the place the engines read, not into `books.*`: a custody, a shortage and a supplier
        // debt each have their own rows, and writing them beside the books left them on the screen
        // and in no total
        _ = await model.writeDoc("بداية الحساب: \(name)") { doc in
            if let next = OpeningEngine.added(doc, kind: key, name: name, amount: figure,
                                              today: DayText.today(), period: doc["per"] as? Double ?? 0) {
                doc = next
            }
        }
        if key == "custody" { custodyName = ""; custodyAmount = "" }
        if key == "shortage" { shortageName = ""; shortageAmount = "" }
        if key == "supplier" { supplierName = ""; supplierAmount = "" }
    }

    private func open() async {
        // the three opening figures are written into the book, so none of them is invented: a blank
        // box stops the open with its own sentence (item 44)
        guard let cashFigure = cashTaken.figure else { model.error = cashTaken.sentence; return }
        guard let stockFigure = stockTaken.figure else { model.error = stockTaken.sentence; return }
        guard let gasFigure = gasTaken.figure else { model.error = gasTaken.sentence; return }
        _ = await model.writeDoc("فتح الحساب") { doc in
            doc = OpeningEngine.opened(doc, cash: cashFigure, stock: stockFigure,
                                       gas: gasFigure, equity: equity,
                                       at: Date().timeIntervalSince1970 * 1000,
                                       openingCash: cashFigure)
        }
    }

    private func openEmpty() async {
        _ = await model.writeDoc("فتح الحساب من صفر") { doc in
            doc = OpeningEngine.opened(doc, cash: 0, stock: 0, gas: 0, equity: 0,
                                       at: Date().timeIntervalSince1970 * 1000,
                                       openingCash: nil)
        }
    }

    private func fillDemo() async {
        let day = model.today
        guard var meals = model.writableRows("meals") else { model.refuseRowsWrite(); return }
        meals.append(["id": "demo1", "date": day, "t": "l", "name": "وجبة تجريبية",
                      "total": 120, "eaters": [], "sub": false,
                      "p": model.rawDoc["per"] ?? 0])
        _ = await model.writeDoc("شهر تجريبي") { doc in
            doc["demo"] = true
            doc["meals"] = meals
        }
    }
}

/// D4: تصحيح رصيد افتتاحي. الشيت بيصحح خانة واحدة في المرة، عشان السطر اللي بيدخل السجل يكون سطر
/// واحد بعينه: الخانة، والقديم، والجديد، والفرق بإشارته. «صحّح» هو الكتابة الوحيدة، و«إلغاء»
/// مابيكتبش حاجة، والرقم زي ما هو مايفتحش الزرار أصلًا.
private struct OpeningCorrectionSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var field: OpeningCorrection.Field = .cash
    @State private var typed = ""
    @State private var busy = false

    /// الرصيد اللي الحساب مفتوح عليه دلوقتي، للخانة المختارة
    private var current: Double { OpeningCorrection.current(model.rawDoc, field) }

    /// اللي اتكتب في الخانة، أو الرصيد الحالي ما دام مفيش رقم مقروء
    private var to: Double {
        NumberField.read(typed).take(field.label, .figure).figure ?? current
    }

    private var changed: Bool { abs(to - current) >= 0.005 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(OpeningCorrection.text("books.correctBody"))
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                    Picker("الخانة", selection: $field) {
                        ForEach(OpeningCorrection.Field.allCases) { one in
                            Text(one.label).tag(one)
                        }
                    }
                    .accessibilityIdentifier("books.correctField")
                    LabeledField(label: field.label, text: $typed, keyboard: .decimalPad,
                                 id: "books.correctAmount",
                                 hint: NumberField.read(typed).typedRefusal(field.label))
                    Text(OpeningCorrection.line(field, from: current, to: to))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(changed ? Theme.label : Theme.muted)
                        .accessibilityIdentifier("books.correctLine")
                } header: {
                    Text(OpeningCorrection.text("books.correctTitle"))
                }
                Section {
                    PrimaryButton(title: OpeningCorrection.text("books.correctConfirm"),
                                  enabled: changed && !busy) {
                        Task { await correct() }
                    }
                    .accessibilityIdentifier("books.correctConfirm")
                    SecondaryButton(title: OpeningCorrection.text("books.correctCancel")) {
                        dismiss()
                    }
                    .accessibilityIdentifier("books.correctCancel")
                }
            }
            .navigationTitle(OpeningCorrection.text("books.correctTitle"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear { typed = NumberText.plain(current) }
        .onChange(of: field) { _ in typed = NumberText.plain(current) }
    }

    private func correct() async {
        guard let figure = NumberField.read(typed).take(field.label, .figure).figure else { return }
        let from = current
        guard abs(figure - from) >= 0.005 else { return }
        busy = true
        // سطر واحد في السجل، بيتكتب وقت «صحّح» بس — وهو نفسه السبب اللي السيرفر بيسجله
        let reason = OpeningCorrection.logLine(field, from: from, to: figure)

        // الرصيد الافتتاحي اللي على السيرفر بيتكتب من مسار التصحيح المسجّل. بعد ما الحساب يفتح،
        // الحفظ العادي على المفتاح ده مرفوض (`opening_balance_locked`)، فبنكتبه من هنا الأول،
        // وبعدها بنكمّل `books` والسجل في الحفظ العادي.
        let drawerOnServer = OpeningCorrection.serverOpeningKey(field) != nil
        if let key = OpeningCorrection.serverOpeningKey(field) {
            if let problem = await model.correctOpeningBalance([key: figure], reason: reason) {
                model.error = problem
                busy = false
                return
            }
            // المستند المحلي لسه على النسخة القديمة: بنقراه من جديد قبل الحفظ اللي بعده
            await model.reloadNow()
        }

        _ = await model.writeDoc(reason) { doc in
            if let next = OpeningCorrection.corrected(doc, field: field, to: figure,
                                                      at: Date().timeIntervalSince1970 * 1000,
                                                      moveDrawer: !drawerOnServer) {
                doc = next
            }
        }
        busy = false
        if model.error == nil { dismiss() }
    }
}

