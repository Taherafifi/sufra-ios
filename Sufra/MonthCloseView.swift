import SwiftUI

/// قفل الشهر: the wizard the web app puts in front of the lock, step by step, and then the
/// lock. Each step says whether it is actually done from the document's own state — a stock
/// count ticked by hand, gas allocated, a drawer count recorded, the audit clean, the statements
/// sent, a backup in the last six hours — rather than eight boxes anyone can tick.
struct MonthCloseView: View {
    @EnvironmentObject var model: AppModel

    @State private var confirmForce = false
    @State private var confirmReopen = false
    @State private var reopenNote = ""

    private var wiz: [String: Any] { model.rawDoc["wiz"] as? [String: Any] ?? [:] }
    private var stockTicked: Bool { (wiz["s1"] as? Bool) ?? false }
    private var skipStatements: Bool { (wiz["skip4"] as? Bool) ?? false }
    private var forceOn: Bool { (wiz["force"] as? Bool) ?? false }

    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }
    private var bookBalance: Double { FinanceEngine.ledgerRows(model.doc, today: model.today).last?.bal ?? 0 }
    private var countedText: String {
        if let n = model.rawDoc["count"] as? Double { return Theme.number(n) }
        if let n = model.rawDoc["count"] as? Int { return Theme.number(Double(n)) }
        if let s = model.rawDoc["count"] as? String, !s.isEmpty { return s }
        return ""
    }
    private var counted: Double? {
        guard !countedText.isEmpty else { return nil }
        return Double(countedText.replacingOccurrences(of: ",", with: ""))
    }

    /// A cylinder is running and a meal is marked as having used it but the gas has not been
    /// spread over the meals yet.
    private var pendingGasMeals: [Meal] {
        model.doc.meals.filter { !$0.gasCylinder.isEmpty && $0.gasCents == nil }
    }
    private var hasCylinder: Bool { !model.doc.gasCylinders.isEmpty }

    private var negativeStock: [StockLine] {
        StockEngine.compute(model.doc).lines.filter { $0.isNegative }
    }
    /// Incidentals with no remaining figure written: the web app treats them as fully used up.
    private var unenteredIncidentals: [String] {
        model.doc.miscStock.keys.filter { model.doc.miscRemaining[$0] == nil }
    }

    private var badFindings: [Finding] {
        AuditEngine.findings(model.doc, today: model.today).filter { $0.severity == "bad" }
    }

    private var sentMap: [String: Any] { model.rawDoc["sent"] as? [String: Any] ?? [:] }
    private var allStatementsSent: Bool {
        !model.doc.officers.isEmpty && model.doc.officers.allSatisfy { sentMap[$0.id] != nil }
    }

    /// A backup within six hours counts, the web app's own rule.
    private var backupFresh: Bool {
        let at: Double
        if let d = model.rawDoc["bkAt"] as? Double { at = d }
        else if let i = model.rawDoc["bkAt"] as? Int { at = Double(i) }
        else { return false }
        guard at > 0 else { return false }
        return Date().timeIntervalSince1970 * 1000 - at < 6 * 3600 * 1000
    }

    private struct Step {
        let title: String
        let ok: Bool
        let detail: String
    }

    private var steps: [Step] {
        var out: [Step] = []
        out.append(Step(title: "جرد المخزون والنثريات المتبقية",
                        ok: stockTicked,
                        detail: stockTicked ? "متعلّم إنك خلّصت الجرد."
                            : "راجع الأرصدة بالعدّ الفعلي، واكتب المتبقي من النثريات، وبعدها علّم الخطوة."))
        if hasCylinder {
            out.append(Step(title: "غاز الأنبوبة",
                            ok: pendingGasMeals.isEmpty,
                            detail: pendingGasMeals.isEmpty
                                ? "مفيش وجبة مستنية توزيع الغاز."
                                : "\(pendingGasMeals.count) وجبة متعلّم عليها استخدام الغاز ولسه ما اتوزّعتش. وزّعها من «غاز الأنبوبة» الأول."))
        }
        out.append(Step(title: "عجز الاستلام والتسليم",
                        ok: true,
                        detail: model.doc.shortages.isEmpty
                            ? "مفيش عجز مسجل."
                            : "\(model.doc.shortages.count) عجز مسجل. راجعه في التحصيل."))
        out.append(Step(title: "عدّ الخزنة",
                        ok: counted != nil,
                        detail: counted == nil
                            ? "الدفتر بيقول \(Theme.number(bookBalance)) جنيه. سجّل اللي عدّيته في دفتر الخزنة."
                            : "العدّ \(countedText) والدفتر \(Theme.number(bookBalance))."))
        out.append(Step(title: "مراجعة البيانات",
                        ok: badFindings.isEmpty,
                        detail: badFindings.isEmpty
                            ? "مفيش ملاحظة خطأ في مراجعة الأرقام."
                            : "\(badFindings.count) بند فيه خطأ: " + badFindings.prefix(3).map { $0.title }.joined(separator: "، ")))
        out.append(Step(title: "إرسال الكشوف للضباط",
                        ok: skipStatements || allStatementsSent,
                        detail: skipStatements ? "متخطّاة." : (allStatementsSent
                            ? "كل الكشوف اتبعتت."
                            : "لسه في ضباط ما استلموش كشفهم. ابعتهم أو علّم إنك هتتخطى الخطوة.")))
        out.append(Step(title: "نسخة احتياطية",
                        ok: backupFresh,
                        detail: backupFresh ? "فيه نسخة في آخر ٦ ساعات." : "خد نسخة قبل القفل."))
        return out
    }

    private var allDone: Bool { steps.allSatisfy { $0.ok } }
    private var canLock: Bool { allDone || (forceOn && confirmForce) }

    var body: some View {
        ScreenList("monthclose.root") {
            Section {
                CardBox {
                    TextLine(label: "الحالة", value: allDone ? "كل الخطوات خلصت." : "لسه في خطوات ناقصة.")
                    TextLine(label: "خطوات خلصت", value: "\(steps.filter { $0.ok }.count) من \(steps.count)")
                }
                .listRowBackground(Theme.card)
            }

            Section {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: step.ok ? "checkmark.circle.fill" : "circle")
                                .foregroundColor(step.ok ? Theme.green : Theme.muted)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(index + 1). \(step.title)")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.label)
                                Text(step.detail)
                                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                            }
                            Spacer()
                        }
                    }
                    .listRowBackground(Theme.card)
                }
                if hasCylinder && !pendingGasMeals.isEmpty {
                    NavigationLink {
                        GasView()
                    } label: {
                        Label("غاز الأنبوبة — وزّع التكلفة", systemImage: "flame")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                    }
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("خطوات القفل")
            }

            if !negativeStock.isEmpty || !unenteredIncidentals.isEmpty {
                Section {
                    ForEach(negativeStock, id: \.name) { line in
                        Text("\(line.name): رصيد \(Theme.number(line.qty)) — بالسالب")
                            .font(.system(size: 12)).foregroundColor(Theme.red)
                            .environment(\.layoutDirection, .leftToRight)
                            .listRowBackground(Theme.card)
                    }
                    if !unenteredIncidentals.isEmpty {
                        Text("نثريات ما اتكتبش متبقيها (هتتحسب اتستهلكت كلها): " + unenteredIncidentals.joined(separator: "، "))
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .listRowBackground(Theme.card)
                    }
                } header: {
                    Text("محتاج مراجعة")
                }
            }

            Section {
                if !stockTicked {
                    Button("خلّصت الجرد") { Task { await setWiz("s1", true) } }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                }
                if !allStatementsSent {
                    Button(skipStatements ? "إلغاء تخطي إرسال الكشوف" : "هتخطى إرسال الكشوف") {
                        Task { await setWiz("skip4", !skipStatements) }
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
                }
            } header: {
                Text("الخطوات اللي بتتعلّم بإيدك")
            }

            Section {
                if !allDone {
                    Toggle("اقفل حتى لو في خطوات ناقصة", isOn: Binding(
                        get: { forceOn },
                        set: { on in Task { await setWiz("force", on) } }
                    ))
                    .font(.system(size: 13))
                    .listRowBackground(Theme.card)
                    if forceOn {
                        Toggle("أكد إنك عايز تقفل بالخطوات الناقصة", isOn: $confirmForce)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                    }
                }
                PrimaryButton(title: "قفل الشهر وترحيل الأرصدة", enabled: canLock) {
                    Task { await lock() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
            } header: {
                Text("القفل")
            }

            if let closed = MonthCloseEngine.closedMonth(model.rawDoc) {
                Section {
                    TextLine(label: "آخر شهر مقفول", value: closed.label)
                    Text("القفل بياخد نسخة من الشهر قبل ما يرحّله. لو فيه غلط، فتحه بيرجّع الوجبات والدفعات والعدّ والأرصدة والمرحّل زي ما كانوا بالظبط، ويمسح القفل. العملية نفسها بتتسجل في «تراجع عن آخر عملية».")
                        .font(.system(size: 11)).foregroundColor(Theme.muted)
                        .listRowBackground(Theme.card)
                    if closed.approved {
                        Text("الشهر ده معتمد في الأرشيف. فك الاعتماد الأول وبعدها افتحه.")
                            .font(.system(size: 12)).foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                    }
                    if !reopenNote.isEmpty {
                        Text(reopenNote)
                            .font(.system(size: 12)).foregroundColor(Theme.red)
                            .listRowBackground(Theme.card)
                    }
                    Button(confirmReopen ? "اضغط تاني وده هيفتح \(closed.label)" : "افتح الشهر اللي اتقفل") {
                        if !confirmReopen {
                            confirmReopen = true
                            reopenNote = ""
                            return
                        }
                        confirmReopen = false
                        Task {
                            if let problem = await model.reopenClosedMonth() {
                                reopenNote = problem
                            }
                        }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(closed.approved ? Theme.muted : Theme.red)
                    .disabled(closed.approved)
                    .listRowBackground(Theme.card)
                } header: {
                    Text("فتح الشهر المقفول")
                }
            }

            if let err = model.error {
                Section {
                    Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
                        .listRowBackground(Color.clear)
                }
            }

            Section {
                Text("القفل بيحفظ الشهر بأرقامه، وبيرحّل الأرصدة للشهر الجديد: الكاش الموجود بيبقى رصيد البداية، والمصروف والوجبات القديمة بتفضل بأرقام فترتها.")
                    .font(.system(size: 11)).foregroundColor(Theme.muted)
                    .listRowBackground(Color.clear)
            }
        }
        .navigationTitle("قفل الشهر")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func setWiz(_ key: String, _ value: Bool) async {
        _ = await model.writeDoc("قفل الشهر: \(key) = \(value ? "تم" : "لأ")") { doc in
            var wiz = doc["wiz"] as? [String: Any] ?? [:]
            wiz[key] = value
            doc["wiz"] = wiz
        }
    }

    private func lock() async {
        let label = "شهر \(Int(model.doc.per))"
        let doc = model.doc
        let today = DayText.today()
        let ok = await model.writeDoc("قفل \(label)") { raw in
            raw = MonthCloseEngine.fold(raw, doc: doc, today: today, label: label)
        }
        if ok { confirmForce = false }
    }
}
