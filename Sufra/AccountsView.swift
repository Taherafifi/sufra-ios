import SwiftUI
import UniformTypeIdentifiers

/// الحساب: every officer's account in one place — what he ate, his incidentals, his share
/// of the supported meals, what he carried over, what he paid, and what is left.
///
/// Incidentals and waste are shared equally over every officer on the books. A meal's cost is
/// split over the men who ate it, and the gas that meal burned follows the meal onto those same
/// men. That is the settled rule, and the header says it in one line so nobody compares these
/// figures with the old ones and wonders.
struct AccountsView: View {
    @EnvironmentObject var model: AppModel

    @State private var paying: AccountRow?
    /// the officer being settled: the sheet that reads his balance against the fee he paid
    @State private var settling: AccountRow?
    @State private var statement: AccountRow?
    @State private var showTable = false

    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }
    private var totals: (due: Double, credit: Double) { StatementEngine.totals(accounts) }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            List {
                // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
                // الشاشة: AccountsView
                if let err = model.error {
                KitSection {
                Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                .listRowBackground(Color.clear)
                }
                
                }
                summary
                if accounts.rows.isEmpty {
                    KitSection {
                        Text("ضيف الضباط الأول من «الضباط».")
                            .font(.system(size: 13)).foregroundColor(Theme.muted)
                            .listRowBackground(Color.clear)
                    }

                } else {
                    // the table sat behind `showTable`, which nothing ever set: he only ever got the
                    // cards and the table was dead code (١٠٨)
                    KitSection {
                        Picker("العرض", selection: $showTable) {
                            Text("كروت").tag(false)
                            Text("جدول").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityIdentifier("accounts.view")
                        .listRowBackground(Theme.card)
                    }

                    KitSection {
                        if showTable { table } else { cards }
                    }

                    payments
                }
            }
            .listStyle(.plain)
            .scrollIndicators(.hidden)
            .tabBarClearance()
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .accessibilityIdentifier("accounts.root")
        }
        .navigationTitle("الحساب")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $paying) { row in
            PaySheet(row: row) { amount, date, id in
                await model.payOfficer(officerID: row.officerID, amount: amount,
                                       date: date, receivedBy: "الخزنة", id: id)
            }
        }
        .sheet(item: $settling) { row in
            SettleSheet(row: row)
        }
        .sheet(item: $statement) { row in
            StatementSheet(row: row,
                           doc: model.doc,
                           battalion: model.member?.battalionName ?? "سفرة",
                           today: model.today,
                           issuer: model.member?.displayName ?? "")
        }
    }

    private var summary: some View {
        KitSection {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 16) {
                    figure("المتبقي على الضباط", totals.due, tint: Theme.red)
                    figure("المستحق للضباط", totals.credit, tint: Theme.green)
                }
                Rectangle().fill(Theme.hairline).frame(height: 1)
                Text("النثريات المستهلكة بتتقسم بالتساوي على كل الضباط. الغاز والهالك الموزّع بيتحسبوا على الوجبات، يعني على اللي أكل. وأكل الوجبة على اللي أكلها. وأساسي الميس اللي الضابط دفعه بيتحسب دفعة مقدّمة على اللي أكله: الصافي في التصفية = حسابه − اللي دفعه.")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.muted)
                HStack(spacing: 14) {
                    Text("نصيب الفرد من النثريات: \(Theme.number(accounts.rate))")
                    Text("وجبات مسجلة: \(Theme.number(accounts.portions)) نصيب")
                    Text("مدعوم: \(Theme.number(accounts.subsTotal))")
                }
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                .environment(\.layoutDirection, .leftToRight)
            }
            .padding(.vertical, 4)
            .listRowBackground(Theme.card)
        }

    }

    private func figure(_ label: String, _ value: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 11)).foregroundColor(Theme.muted)
            Text(Theme.number(value))
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(tint)
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    private var cards: some View {
        ForEach(accounts.rows, id: \.officerID) { row in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(row.name).font(.system(size: 15, weight: .semibold)).foregroundColor(Theme.label)
                    Spacer()
                    Text(balanceText(row))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(row.standing > 0.005 ? Theme.red : (row.standing < -0.005 ? Theme.green : Theme.muted))
                        .environment(\.layoutDirection, .leftToRight)
                }
                HStack(spacing: 10) {
                    Text("أكل \(Theme.number(row.own))")
                    Text("نثريات \(Theme.number(row.incidentals))")
                    Text("غاز \(Theme.number(row.gas))")
                    Text("مدعوم \(Theme.number(row.share - row.nc))")
                    if abs(row.opening) > 0.005 { Text("مرحّل \(Theme.number(row.opening))") }
                }
                .font(.system(size: 11))
                .foregroundColor(Theme.muted)
                // his custody, the figure المراقبة names: money in his hand, or money the mess
                // owes him, which the balance above does not carry and no other screen showed
                let custody = BalanceEngine.custodyBalance(model.doc, row.name)
                if abs(custody) > 0.005 {
                    Text(custody < 0
                         ? "الميس مديون له \(Theme.number(-custody)) عهدة"
                         : "معاه عهدة \(Theme.number(custody))")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(custody < 0 ? Theme.red : Theme.muted)
                }
                if let settle = SettleEngine.settle(model.doc, officerID: row.officerID) {
                    Text(settleLine(settle))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(settle.paid ? Theme.green : Theme.terra)
                }
                // ثلاثة أزرار في صف واحد جوه List: الصف بياخد اللمسة لو الزرار style عادي،
                // فالتلاتة كانوا بيدوسوا ومابيعملوش حاجة (نفس عيب البند ٢٧٧). borderless بيدي
                // كل زرار هدفه، والـidentifier بيدي التست حاجة يدوسها بالاسم (بند ٢٦٥).
                HStack(spacing: 8) {
                    Text(payLine(row))
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                    Spacer()
                    Button("كشف") { statement = row }
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("accounts.statement")
                    Button("دفع") { paying = row }
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("accounts.pay")
                    Button("تصفية") { settling = row }
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("accounts.settle")
                }
            }
            .padding(.vertical, 3)
            .listRowBackground(Theme.card)
        }
    }

    /// The settle on his row, at the figure it stands at now. An unpaid one is recomputed, and the
    /// figure it was recorded on is named beside it, so a row recorded before the numbers moved
    /// never prints a total that the man's own account contradicts.
    private func settleLine(_ s: SettleRecord) -> String {
        let live = SettleEngine.shownNet(model.doc, s)
        var text = "تصفية: " + SettleEngine.amountText(live) + " · " + s.stateText
        if !s.paid && abs(live - s.net) > 0.005 {
            text += " (اتسجلت على " + Theme.number(abs(s.net)) + ")"
        }
        // a settle whose man is off the roll cannot be recomputed: the row says which day's figure
        // it will pay, and why, before he presses
        if !s.paid, SettleEngine.liveNet(model.doc, officerID: s.officer) == nil {
            text += " · " + SettleEngine.offRosterNote(s)
        }
        return text
    }

    /// What he handed over, and what he took back when his settle was paid, so the card says both
    /// figures instead of leaving the payout out of a line called «دفع».
    private func payLine(_ row: AccountRow) -> String {
        var text = "الإجمالي " + Theme.number(row.total) + " · دفع " + Theme.number(row.paid + row.feePaid)
        if row.takenBack > 0.005 { text += " · أخد " + Theme.number(row.takenBack) }
        return text
    }

    /// Six money columns that add up to الصافي: أكل + نثريات+غاز + مدعوم + مرحّل − مدفوع. «مرحّل»
    /// و«مدعوم» كانوا ناقصين، فالصف ماكانش بيجمع، والقاعدة بقت في `AccountColumns` (١٠٨). العرض
    /// بيتسحب أفقيًا عشان الستة يبانوا بأرقام مقروءة على موبايل ٣٩٣ نقطة.
    private var table: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            VStack(spacing: 4) {
                HStack(spacing: 8) {
                    Text("الضابط").frame(width: 92, alignment: .leading)
                    Text("أكل").frame(width: 56, alignment: .trailing)
                    Text("نثريات+غاز").frame(width: 66, alignment: .trailing)
                    Text("مدعوم").frame(width: 56, alignment: .trailing)
                    Text("مرحّل").frame(width: 56, alignment: .trailing)
                    Text("مدفوع").frame(width: 56, alignment: .trailing)
                    Text("الصافي").frame(width: 62, alignment: .trailing)
                }
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Theme.muted)
                ForEach(accounts.rows, id: \.officerID) { row in
                    HStack(spacing: 8) {
                        Text(row.name).frame(width: 92, alignment: .leading)
                        Text(Theme.number(row.own)).frame(width: 56, alignment: .trailing)
                        Text(Theme.number(row.nc)).frame(width: 66, alignment: .trailing)
                        Text(Theme.number(row.share - row.nc)).frame(width: 56, alignment: .trailing)
                        Text(Theme.number(row.opening)).frame(width: 56, alignment: .trailing)
                        Text(Theme.number(row.paid + row.feePaid - row.takenBack))
                            .frame(width: 56, alignment: .trailing)
                        // الصافي بيتحسب بالقاعدة المشتركة مش بجمع بإيد هنا، عشان الجدول والتست
                        // يقراوا من مكان واحد (١٠٨)
                        Text(Theme.number(AccountColumns.net(
                            eaten: row.own,
                            incidentals: row.nc,
                            subsidised: row.share - row.nc,
                            carried: row.opening,
                            paid: row.paid + row.feePaid - row.takenBack)))
                            .frame(width: 62, alignment: .trailing)
                    }
                    .font(.system(size: 11))
                    .foregroundColor(Theme.label)
                    .environment(\.layoutDirection, .leftToRight)
                    .contentShape(Rectangle())
                    .onTapGesture { paying = row }
                }
            }
            .padding(.vertical, 2)
        }
        .listRowBackground(Theme.card)
    }

    /// The one figure for one man: his balance less the fee he paid, and nothing once his settle
    /// was paid. The same number الضباط and التصفية show, never a second reading of it.
    private func balanceText(_ row: AccountRow) -> String {
        if abs(row.standing) < 0.5 { return "خالص" }
        return row.standing > 0 ? "يدفع \(Theme.number(row.standing))" : "ياخد \(Theme.number(-row.standing))"
    }

    /// Who paid: the name written on the payment first, so the line still reads properly after
    /// the officer is taken off the roll, and never a bare id.
    private func paymentName(_ pay: Payment) -> String {
        if !pay.officerName.isEmpty { return pay.officerName }
        return model.doc.officers.first { $0.id == pay.officer }?.name ?? ""
    }

    private var payments: some View {
        KitSection("آخر الدفعات") {
            // a settle's own movement is not a payment: it is the record of a closed account, and
            // التصفية is where it is undone. Leaving it here offered a delete that must not exist.
            let list = Array(model.doc.pays.enumerated().filter {
                !$0.element.id.hasPrefix(SettleEngine.movementPrefix)
            }).reversed()
            if list.isEmpty {
                Text("مفيش دفعات.").font(.system(size: 12)).foregroundColor(Theme.muted)
                    .listRowBackground(Theme.card)
            } else {
                ForEach(Array(list), id: \.offset) { pair in
                    let pay = pair.element
                    PaymentRowView(name: paymentName(pay), date: pay.d,
                                   receivedBy: pay.receivedBy, amount: pay.amount)
                    .listRowBackground(Theme.card)
                    .swipeActions {
                        Button(role: .destructive) {
                            Task { await model.deletePayment(at: pair.offset) }
                        } label: { Label("حذف", systemImage: "trash") }
                    }
                }
            }
        }

    }
}

// MARK: - sheets

private struct PaySheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var model: AppModel
    let row: AccountRow
    let onSave: (Double, String, String) async -> Bool

    @State private var amount = ""
    @State private var date = ""
    @State private var busy = false
    /// One key for this sheet: the row it writes carries it, so a second press cannot record the
    /// same payment twice even if the first write is still in flight.
    @State private var payID = "pay:" + UUID().uuidString

    /// What the box gives the payment (item 44): a figure bigger than zero, or the sentence that
    /// stops it. A payment is money leaving his account, so it is never written from a guess.
    private var valueTaken: NumberField.Taken { NumberField.read(amount).takePositive("المبلغ") }
    private var value: Double { valueTaken.figure ?? 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section("دفعة على \(row.name)") {
                    HStack {
                        Text("المبلغ").font(.system(size: 13)).foregroundColor(Theme.muted)
                        TextField("0", text: $amount)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("accounts.pay.amount")
                    }
                    NumberHint(sentence: NumberField.read(amount).typedRefusal("المبلغ"))
                                        DayField(label: "التاريخ", day: $date, id: "accounts.pay.date")
                }
                KitSection {
                    Text("الصافي عليه دلوقتي \(Theme.number(row.standing)) جنيه. الدفعة بتتخصم من حسابه في سطره. وتصفية حسابه مع أساسي الميس ليها شاشتها: «تصفية» جنب اسمه.")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                }

            }
            .navigationTitle("دفع")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(busy ? "بيحفظ..." : "حفظ") { Task { await submit() } }
                        .disabled(busy || valueTaken.figure == nil)
                }
            }
        }
    }

    /// One press, one row. The flag is set before the first await, so a second tap on the same
    /// button finds it set and returns instead of writing the payment again.
    private func submit() async {
        guard !busy else { return }
        guard let value = valueTaken.figure else { model.error = valueTaken.sentence; return }
        busy = true
        defer { busy = false }
        if await onSave(value, date, payID) { dismiss() }
    }
}

private struct StatementSheet: View {
    @Environment(\.dismiss) private var dismiss
    let row: AccountRow
    let doc: BattalionData
    let battalion: String
    let today: String
    /// the manager whose name goes on the sheet as its issuer
    let issuer: String

    private var meals: [StatementEngine.MealLine] {
        StatementEngine.meals(doc, officerID: row.officerID)
    }

    /// The statement written to a real file on the device. Sharing a file URL is the plainest
    /// thing ShareLink can take, and the file carries the officer's name.
    @State private var pdfFile: URL?

    private func writePDF() {
        #if DEBUG
        // حقن فشل مقصود: «مقدرتش أجهّز ملف الكشف. جرّب تفتحه تاني.» (`AccountsView.swift:434`،
        // #357) بيظهر لما الملف ما يتكتبش. المتغير ده بيمنع الكتابة على نسخة الديمو وبس.
        if ProcessInfo.processInfo.environment["SUFRA_DEMO_PDF_FAIL"] == "1" {
            pdfFile = nil
            return
        }
        #endif
        let data = StatementDocument.pdf(doc: doc, row: row, name: row.name,
                                         meta: .init(issuer: issuer,
                                                     issued: StatementDocument.stamp()))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("كشف-\(row.name).pdf")
        do {
            try data.write(to: url, options: .atomic)
            pdfFile = url
        } catch {
            pdfFile = nil
        }
    }

    var body: some View {
        NavigationStack {
            List {
                KitSection {
                    ForEach(Array(StatementEngine.lines(row).enumerated()), id: \.offset) { _, line in
                        StatementLineRow(label: line.label, value: line.value, isTotal: line.isTotal)
                            .listRowBackground(Theme.card)
                    }
                }

                KitSection("وجباته") {
                    if meals.isEmpty {
                        Text("مفيش وجبات على حسابه.").font(.system(size: 12)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    } else {
                        ForEach(Array(meals.enumerated()), id: \.offset) { _, meal in
                            HStack {
                                Text(HomeEngine.dayLabel(meal.date) + " · " + meal.name)
                                    .font(.system(size: 12)).foregroundColor(Theme.label)
                                Spacer()
                                Text(Theme.number(meal.amount))
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Theme.terra)
                                    .environment(\.layoutDirection, .leftToRight)
                            }
                            .listRowBackground(Theme.card)
                        }
                    }
                }

                KitSection {
                    if let pdfFile {
                        ShareLink(item: pdfFile) {
                            Text("مشاركة الكشف PDF")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.terra)
                        }
                    } else {
                        Text("مقدرتش أجهّز ملف الكشف. جرّب تفتحه تاني.")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.muted)
                    }
                }

            }
            .navigationTitle("كشف \(row.name)")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: writePDF)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("تم") { dismiss() } }
            }
        }
    }
}

/// One line of a printed statement: the label on the right, the figure on the left, and a total set
/// heavier than the rest. The two ternaries are worked out once, outside the body.
struct StatementLineRow: View {
    let label: String
    let value: Double
    let isTotal: Bool

    private var size: CGFloat { isTotal ? 14 : 13 }
    private var weight: Font.Weight { isTotal ? .semibold : .regular }
    private var labelColor: Color { isTotal ? Theme.label : Theme.muted }

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: size, weight: weight))
                .foregroundColor(labelColor)
            Spacer()
            Text(Theme.number(value))
                .font(.system(size: size, weight: weight))
                .foregroundColor(Theme.label)
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}

/// One payment line in آخر الدفعات: who paid, when, how much, and who received it. The name is
/// settled before the body runs, so a payment keeps a name after its officer leaves the roll.
struct PaymentRowView: View {
    let name: String
    let date: String
    let receivedBy: String
    let amount: Double

    private var shownName: String { name.isEmpty ? "ضابط مش في القايمة" : name }
    private var detail: String {
        let day = HomeEngine.dayLabel(date)
        return receivedBy.isEmpty ? day : day + " · استلمها " + receivedBy
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(shownName).font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.label)
                Text(detail)
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .environment(\.layoutDirection, .leftToRight)
            }
            Spacer()
            Text(Theme.number(amount))
                .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.green)
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}
