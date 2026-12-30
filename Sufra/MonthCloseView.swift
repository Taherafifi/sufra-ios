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
    @State private var lockNote = ""
    @State private var correcting = false

    private var wiz: [String: Any] { model.rawDoc["wiz"] as? [String: Any] ?? [:] }
    private var stockTicked: Bool { (wiz["s1"] as? Bool) ?? false }
    private var skipStatements: Bool { (wiz["skip4"] as? Bool) ?? false }
    private var forceOn: Bool { (wiz["force"] as? Bool) ?? false }

    private var accounts: Accounts { BalanceEngine.accounts(model.doc) }
    private var bookBalance: Double { FinanceEngine.ledgerRows(model.doc, today: model.today).last?.bal ?? 0 }
    /// The drawer figure on the document, and why it cannot stand for this period's drawer.
    private var counted: Double? { CashCount.value(model.rawDoc) }
    private var countedText: String { counted.map { Theme.number($0) } ?? "" }
    private var countProblem: String? {
        CashCount.problem(model.rawDoc, doc: model.doc, today: model.today)
    }
    private var countDayText: String {
        let day = CashCount.day(model.rawDoc)
        return day.isEmpty ? "من غير يوم" : HomeEngine.dayLabel(day)
    }

    /// What the عدّ الخزنة step says: the count against what the books expected when it was taken,
    /// not against the drawer as it stands today.
    private var countDetail: String {
        guard let saved = CountRecord.read(model.rawDoc) else {
            return "الدفتر بيقول \(Theme.number(bookBalance)) جنيه. سجّل اللي عدّيته في دفتر الخزنة."
        }
        return CountRecord.comparison(saved, bookNow: bookBalance).message
    }

    /// The meals marked as having used the gas of the cylinder in use that has not been spread
    /// over them yet, counted by the engine so the screen and the refusal agree.
    private var pendingGasMeals: [Meal] { MonthCloseEngine.pendingGas(model.doc) }
    /// Why the month cannot be locked yet, in the web app's words, or nil when it can.
    private var gasProblem: String? { MonthCloseEngine.closeProblem(model.doc) }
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

    /// The marks that still stand for the officers' figures as they are now: a statement whose
    /// numbers moved after it went out is one he has not seen.
    private var sentMap: [String: String] {
        StatementsEngine.current(model.rawDoc, rows: accounts.rows)
    }
    private var allStatementsSent: Bool {
        !model.doc.officers.isEmpty && model.doc.officers.allSatisfy { sentMap[$0.id] != nil }
    }

    /// A document with a closed month behind it. The close writes the flag and nothing used to read
    /// it, so the screen could not tell a book that was closed from one that never was.
    private var lockedLine: String? {
        guard MonthCloseEngine.isLocked(model.rawDoc) else { return nil }
        return "الكتب مقفولة على الشهر اللي فات، والحركات بتتسجل في الفترة "
            + Theme.number(model.doc.per) + "."
    }

    /// A backup within six hours counts, the web app's own rule. The engine works it out so the
    /// screen and the test read the same rule, and so the step has a writer to read from.
    private var backupFresh: Bool { MonthCloseEngine.backupFresh(model.rawDoc) }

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
                                : (gasProblem ?? "")))
        }
        let stranded = GasEngine.stranded(model.doc)
        if !stranded.isEmpty {
            out.append(Step(title: "أنبوبة مقفولة وفيها باقي",
                            ok: false,
                            detail: stranded.map { $0.text }.joined(separator: " ")
                                + " " + (stranded.first?.fix ?? "")))
        }
        out.append(Step(title: "عجز الاستلام والتسليم",
                        ok: true,
                        detail: model.doc.shortages.isEmpty
                            ? "مفيش عجز مسجل."
                            : "\(model.doc.shortages.count) عجز مسجل. راجعه في التحصيل."))
        // a settle that was recorded and never paid is the month's own refusal: the step names each
        // man and his amount, and canLock below refuses for the same reason the write does
        let unpaidSettles = SettleEngine.unpaid(model.doc)
        out.append(Step(title: "تصفيات الضباط",
                        ok: unpaidSettles.isEmpty,
                        detail: unpaidSettles.isEmpty
                            ? "كل تصفيات الضباط اتدفعت."
                            : unpaidSettles.map {
                                $0.name + " " + Theme.number(abs(SettleEngine.shownNet(model.doc, $0))) + " جنيه"
                              }
                                .joined(separator: " · ")
                                + " — افتح «الضباط» وسجّل «اتدفع» أو «لسه»، وإلا الشهر مش هيتقفل."))
        out.append(Step(title: "عدّ الخزنة",
                        ok: countProblem == nil,
                        detail: countProblem ?? countDetail))
        out.append(Step(title: "مراجعة البيانات",
                        ok: badFindings.isEmpty,
                        detail: badFindings.isEmpty
                            ? "مفيش ملاحظة خطأ في مراجعة الأرقام."
                            : "\(badFindings.count) بند فيه خطأ: " + badFindings.prefix(3).map { $0.title }.joined(separator: "، ")))
        out.append(Step(title: "إرسال الكشوف للضباط",
                        ok: skipStatements || allStatementsSent,
                        detail: skipStatements ? "متخطّاة." : (allStatementsSent
                            ? "كل الكشوف اتبعتت."
                            : "لسه في ضباط ما استلموش كشفهم. افتح إرسال الكشوف من تحت، أو علّم إنك هتتخطى الخطوة.")))
        out.append(Step(title: "نسخة احتياطية",
                        ok: backupFresh,
                        detail: backupFresh ? "فيه نسخة في آخر 6 ساعات." : "خد نسخة قبل القفل."))
        return out
    }

    private var allDone: Bool { steps.allSatisfy { $0.ok } }
    /// Everything the write refuses on: the gas that was never spread, the settle recorded and never
    /// paid, a month that closed and left nothing behind it, and a drawer count that disagrees with
    /// the book. None of them can be forced past, because the close itself will not take them.
    private var closeProblem: String? {
        MonthCloseEngine.rawCloseProblem(model.rawDoc, doc: model.doc, today: model.today)
    }
    /// The refusals the gas section does not carry, so each one is said in its own place instead of
    /// being folded into a message about gas.
    private var otherProblem: String? {
        guard let problem = closeProblem, problem != gasProblem else { return nil }
        return problem
    }
    private var canLock: Bool { closeProblem == nil && (allDone || (forceOn && confirmForce)) }

    var body: some View {
        ScreenList("monthclose.root") {
            // ١٧٤: رسالة الرفض فوق، عند عين اللي بيدوس
            // الشاشة: Step
            if let err = model.error {
            KitSection {
            Text(err).font(.system(size: 13)).foregroundColor(Theme.red)
            .listRowBackground(Color.clear)
            }
            
            }
            KitSection {
                CardBox {
                    TextLine(label: "الحالة", value: allDone ? "كل الخطوات خلصت." : "لسه في خطوات ناقصة.")
                    TextLine(label: "خطوات خلصت", value: "\(steps.filter { $0.ok }.count) من \(steps.count)")
                    // المدة الفعلية للفترة اللي هتتقفل: من أول يوم لآخر يوم، مش عدد أيام الشهر
                    if let length = MonthCloseEngine.periodLength(model.doc, today: model.today) {
                        TextLine(label: "مدة الفترة", value: MonthCloseEngine.lengthText(length))
                    }
                    if let lockedLine {
                        Text(lockedLine)
                            .font(.system(size: 11)).foregroundColor(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .listRowBackground(Theme.card)
            }


            KitSection("خطوات القفل") {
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
            }


            if !negativeStock.isEmpty || !unenteredIncidentals.isEmpty {
                KitSection("محتاج مراجعة") {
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
                }

            }

            KitSection("الخطوات اللي بتتعلّم بإيدك") {
                if !stockTicked {
                    Button("خلّصت الجرد") { Task { await setWiz("s1", true) } }
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                        .listRowBackground(Theme.card)
                }
                if !allStatementsSent {
                    NavigationLink {
                        StatementsView()
                    } label: {
                        Text("افتح إرسال الكشوف").font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.terra)
                    }
                    .listRowBackground(Theme.card)
                    Button(skipStatements ? "إلغاء تخطي إرسال الكشوف" : "هتخطى إرسال الكشوف") {
                        Task { await setWiz("skip4", !skipStatements) }
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    .listRowBackground(Theme.card)
                }
            }


            if let strandedProblem = GasEngine.strandedProblem(model.doc) {
                KitSection("غاز مش محسوب في المرحّل") {
                    Text(strandedProblem)
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                    NavigationLink {
                        GasView()
                    } label: {
                        Label("غاز الأنبوبة — افتحها أو سجّل إن الباقي خلص", systemImage: "flame")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    }
                    .listRowBackground(Theme.card)
                }

            }

            if let problem = gasProblem {
                KitSection("مش هينفع تقفل الشهر دلوقتي") {
                    Text(problem)
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                    NavigationLink {
                        GasView()
                    } label: {
                        Label("غاز الأنبوبة — وزّع التكلفة على الوجبات", systemImage: "flame")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.terra)
                    }
                    .listRowBackground(Theme.card)
                }

            }

            if let problem = otherProblem {
                KitSection("مش هينفع تقفل الشهر دلوقتي") {
                    Text(problem)
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }

            }

            KitSection("القفل") {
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
                PrimaryButton(title: gasProblem == nil
                              ? "قفل الشهر وترحيل الأرصدة"
                              : "قفل الشهر — وزّع الغاز الأول (\(pendingGasMeals.count) وجبة)",
                              enabled: canLock) {
                    Task { await lock() }
                }
                .listRowBackground(Theme.card)
                .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                if !lockNote.isEmpty {
                    Text(lockNote)
                        .font(.system(size: 12)).foregroundColor(Theme.red)
                        .listRowBackground(Theme.card)
                }
            }


            if let closed = MonthCloseEngine.closedMonth(model.rawDoc) {
                KitSection("فتح الشهر المقفول") {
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
                    Button("تصحيح شهر مقفول") { correcting = true }
                        .font(.system(size: 13, weight: .semibold))
                        .accessibilityIdentifier("monthclose.correct")
                        .listRowBackground(Theme.card)
                        .sheet(isPresented: $correcting) {
                            MonthCorrectionSheet(closed: closed).environmentObject(model)
                        }
                    Button(confirmReopen ? "اضغط تاني وده هيفتح \(closed.label)" : "افتح الشهر اللي اتقفل") {
                        if !confirmReopen {
                            confirmReopen = true
                            reopenNote = ""
                            return
                        }
                        confirmReopen = false
                        Task {
                            // الدوسة الأولى بتعرض التحذير اللي بيسمّي النشاط، والدوسة التانية
                            // هي الموافقة عليه — والفتح بيعدّي بـ`confirmed: true` بس.
                            if let warning = MonthCloseGate.reopenWarning(model.doc) {
                                reopenNote = warning
                            }
                            if let problem = await model.reopenClosedMonth(confirmed: true) {
                                reopenNote = problem
                            }
                        }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(closed.approved ? Theme.muted : Theme.red)
                    .disabled(closed.approved)
                    .listRowBackground(Theme.card)
                }

            }


            KitSection {
                Text("القفل بيحفظ الشهر بأرقامه، وبيرحّل اللي ليّا كله للشهر الجديد — الكاش + البضاعة + النثريات المتبقية + الغاز + العهدة + اللي على العساكر والضباط والموردين، يعني رقم كارت «ليّا». الوجبات والدفعات بتتقفل وتتأرشف بأرقام فترتها، وما بتيجيش مع الشهر الجديد.")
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
        // the screen has already shown this above the button; the engine refuses it as well, so
        // the month cannot be closed over undistributed gas, an unbooked drawer difference or a
        // period with nothing in it, from any path
        if let problem = closeProblem {
            lockNote = problem
            return
        }
        var refused = false
        let ok = await model.writeDoc("قفل \(label)") { raw in
            guard let folded = MonthCloseEngine.fold(raw, doc: doc, today: today, label: label) else {
                refused = true
                return
            }
            raw = folded
        }
        lockNote = refused ? (closeProblem ?? "الشهر مش جاهز للقفل.") : ""
        if ok && !refused { confirmForce = false }
    }
}
