import Foundation

/// One thing المراقبة wants the manager to look at. Same shape as the web app's
/// findings: a title, why it matters, what to do, and how serious it is.
struct Finding {
    let id: String
    /// "bad" comes first, then "warn"
    let severity: String
    let title: String
    let why: String
    let fix: String
    /// which screen the manager should open
    let place: String
}

/// Port of the checks the web app runs by itself (monChecks). A finding the
/// engine can plan a fix for carries that plan (MonitorPlan), and the screen
/// asks the manager to confirm before applying it (MonitorView.confirmSheet,
/// AppModelMonitor.applyPlan).
enum MonitorEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// What an officer still owes of the mess deposit: reqOf(o) − dep(o).
    static func depositShort(_ doc: BattalionData, _ o: Officer) -> Double {
        max(0, rd(FinanceEngine.required(doc, o) - FinanceEngine.depositOf(doc, o)))
    }

    /// The six figures the review panel prints beside the findings.
    static let panelFigures = 6

    /// How many checks ran, worked out where the findings are: this screen's list already holds the
    /// audit's findings, so the panel that added the audit's count on top of it counted every audit
    /// finding twice.
    static func checks(_ doc: BattalionData, today: String) -> Int {
        findings(doc, today: today).count + panelFigures
    }

    /// Payments the app refused because they were more than the man owes. They are kept on the
    /// document and named here: money asked for and not taken is the manager's business, and a
    /// refusal nobody sees is the same as a silent write.
    static func overPaymentFindings(_ doc: BattalionData) -> [Finding] {
        doc.payOver.map { row in
            let name = doc.officers.first { $0.id == row.officer }?.name ?? row.officer
            return Finding(id: "over:" + row.id,
                           severity: "warn",
                           title: name + ": دفعة " + NumberText.plain(row.amount) + " جنيه اترفضت",
                           why: row.why,
                           fix: "المستحق عليه " + NumberText.plain(row.owed)
                               + " جنيه. صحّح المبلغ، ولو الفلوس اتقبضت فعلًا سجّل الباقي كعهدة.",
                           place: "التحصيل")
        }
    }

    /// أول أنبوبة لكل معرّف، بترتيب المستند: البناء ده ما بيكسرش على معرّف مكرر، والاختيار ثابت —
    /// نفس المستند بيطلع نفس النتيجة كل مرة، مش على حسب ترتيب قاموس عشوائي.
    ///
    /// **التكرار مش بيتشال من الحساب**: `BalanceEngine.gasBalance` بيجمع باقي **كل** الأنابيب
    /// (`BalanceEngine.swift:262`)، فأنبوبة تانية بالمعرّف نفسه بتتحسب معاها. الدالة دي بتختار
    /// صف واحد للعرض/للنداء بس، مش بتقول إن التاني مالوش قيمة.
    static func firstByID(_ cylinders: [GasCylinder]) -> [String: GasCylinder] {
        var out: [String: GasCylinder] = [:]
        for c in cylinders where out[c.id] == nil { out[c.id] = c }
        return out
    }

    static func findings(_ doc: BattalionData, today: String) -> [Finding] {
        var out: [Finding] = overPaymentFindings(doc)

        // 1. meals still carrying a gas cylinder that is closed or gone
        let cylinders = firstByID(doc.gasCylinders)
        var byCylinder: [String: [Meal]] = [:]
        for m in doc.meals where !m.gasCylinder.isEmpty && m.gasCents == nil {
            let closed = cylinders[m.gasCylinder]?.closed ?? false
            let missing = cylinders[m.gasCylinder] == nil
            if closed || missing {
                byCylinder[m.gasCylinder, default: []].append(m)
            }
        }
        for (id, meals) in byCylinder {
            let tail = String(id.suffix(4))
            let closed = cylinders[id]?.closed ?? false
            out.append(Finding(id: "tag:" + id,
                               severity: "bad",
                               title: "\(meals.count) وجبة لسه عليها «استخدمت غاز» من "
                                   + (closed ? "أنبوبة خلصت" : "أنبوبة مش موجودة"),
                               why: "الأنبوبة #\(tail) " + (closed ? "خلصت" : "مش موجودة في السجل")
                                   + "، فمفيش حاجة تتوزّع عليها. الوجبات دي معلّمة بالغلط وبتبان كأنها مستنية توزيع.",
                               fix: "هشيل العلامة من الوجبات دي. مفيش مبلغ هيتغيّر لأنها ما اتوزّعتش أصلًا.",
                               place: "الوجبات"))
        }

        // a cylinder marked closed while it still holds gas: its value is in neither the gas
        // balance nor the carried figure, and both agree with each other while both are short
        for item in GasEngine.stranded(doc) {
            out.append(Finding(id: "closedgas:" + item.id,
                               severity: "bad",
                               title: "أنبوبة مقفولة وفيها باقي: " + NumberText.plain(item.amount) + " جنيه",
                               why: item.text + " قيمتها مش داخلة في غاز الأنبوبة ولا في المرحّل،"
                                   + " فالحساب ناقص بقيمتها.",
                               fix: item.fix,
                               place: "غاز الأنبوبة"))
        }

        // معرّف أنبوبة مكرر: السجل نفسه مش مظبوط، والمراقبة تقول كده بدل ما تفترض إنه مستحيل.
        // النص بيقول الحقيقتين مع بعض: المراقبة والوجبات بيقروا أول أنبوبة بالمعرّف، ورصيد الغاز
        // (BalanceEngine.gasBalance) بيجمع كل الأنابيب المفتوحة فالمكررة بتزوّده — يعني الرصيد
        // المعروض ممكن يبقى منفوخ. عشان كده bad مش warn. نصيحة بس: مفيش حذف ولا دمج من هنا،
        // وBalanceEngine نفسه ما بيتلمسش — ده غاز وفلوس وقراره مش هنا.
        var idCounts: [String: Int] = [:]
        for c in doc.gasCylinders { idCounts[c.id, default: 0] += 1 }
        for (id, count) in idCounts.sorted(by: { $0.key < $1.key }) where count > 1 {
            let tail = String(id.suffix(4))
            out.append(Finding(id: "cylid:" + id,
                               severity: "bad",
                               title: "\(count) أنبوبة بنفس المعرّف #\(tail)",
                               why: "سجل الغاز فيه \(count) أنبوبة بالمعرّف #\(tail). المراقبة والوجبات"
                                   + " بيقروا أول واحدة بالمعرّف ده، ورصيد الغاز بيجمع كل الأنابيب المفتوحة"
                                   + " فالمكررة بتزوّده — يعني الرصيد المعروض ممكن يبقى أكبر من الحقيقة،"
                                   + " والمراقبة ما تقدرش تقول أنهي واحدة الصح.",
                               fix: "راجع سجل الغاز: واحدة منهم بس هي الأنبوبة الحقيقية. مفيش حذف ولا دمج من هنا.",
                               place: "غاز الأنبوبة"))
        }

        // more than one cylinder in the period, the web app's own warning with the money in it
        let gasBuys = doc.buys.filter { $0.k == "gas" && $0.per == doc.per }
        if gasBuys.count > 1 {
            let money = gasBuys.reduce(0.0) { $0 + $1.total }
            out.append(Finding(id: "cylinders",
                               severity: "warn",
                               title: "أنبوبة غاز أكتر من مرة في الفترة: \(gasBuys.count) أنبوبة (\(NumberText.plain(money)) جنيه)",
                               why: "الفترة فيها \(gasBuys.count) أنبوبة غاز مسجلة، وده مش معتاد في شهر واحد — يا إما أنبوبة اتسجلت مرتين، يا إما واحدة بتاعة فترة تانية.",
                               fix: "راجع سجل الغاز قبل القفل.",
                               place: "المشتريات"))
        }

        // 2. meals with no money and no ingredients
        let empty = doc.meals.filter { !($0.total > 0.005) && $0.ings.isEmpty }
        if !empty.isEmpty {
            out.append(Finding(id: "noprice0",
                               severity: "bad",
                               title: "\(empty.count) وجبة متسجلة من غير مبلغ ومن غير مكونات",
                               why: "سعرها صفر ومفيش فيها مكونات، فغالبًا اتسجلت بالغلط أو قبل ما تكمّلها.",
                               fix: "هحذفها وأحطها في السلة. مفيش فلوس هتتغيّر لأنها بصفر.",
                               place: "الوجبات"))
        }

        // 3. duplicate meals
        var seen = Set<String>()
        var duplicates: [Meal] = []
        for m in doc.meals {
            let key = [m.date, m.t, m.name.trimmingCharacters(in: .whitespaces),
                       String(Int((m.total * 100).rounded())),
                       m.eaters.sorted().joined(separator: "+"),
                       String(m.ings.count)].joined(separator: "|")
            if seen.contains(key) {
                duplicates.append(m)
            } else {
                seen.insert(key)
            }
        }
        if !duplicates.isEmpty {
            out.append(Finding(id: "dup",
                               severity: "warn",
                               title: "\(duplicates.count) وجبة مكررة بالحرف",
                               why: "نفس اليوم ونفس النوع ونفس الاسم ونفس المبلغ ونفس الآكلين — أغلب الظن اتسجلت مرتين.",
                               fix: "هسيب أول نسخة وأحذف الباقي للسلة.",
                               place: "الوجبات"))
        }

        // 4. a bought ingredient with no price: his share comes out too low
        let unpriced = doc.meals.filter { m in
            !m.sub && m.ings.contains { $0.s != "i" && !($0.p > 0) }
        }
        if !unpriced.isEmpty {
            out.append(Finding(id: "noprice",
                               severity: "warn",
                               title: "\(unpriced.count) وجبة فيها مكوّن من المشتريات من غير سعر",
                               why: "المكوّن ده مش داخل في تكلفة الوجبة، فنصيب الضباط منها طالع أقل من الحقيقة. الوجبة المدعومة واللي كلها صرف مش داخلة هنا — صفرهم صح.",
                               fix: "افتح الوجبة واكتب سعر المكوّن.",
                               place: "الوجبات"))
        }

        // 5. the period has been open for a while
        let open = openDays(doc, today: today)
        if !doc.officers.isEmpty && open >= 1 {
            out.append(Finding(id: "open",
                               severity: "warn",
                               title: "الفترة مفتوحة من \(open) يوم",
                               why: "من غير قفل، أرصدة الضباط والمخزون والنثريات بتتنقل غلط للشهر الجاي.",
                               fix: "اقفل الشهر من المزيد ← قفل الشهر لما تخلّص.",
                               place: "قفل الشهر"))
        }

        // 6. officers with no phone number
        let noPhone = doc.officers.filter { $0.ph.trimmingCharacters(in: .whitespaces).isEmpty }
        if !noPhone.isEmpty {
            out.append(Finding(id: "phone",
                               severity: "warn",
                               title: officersWord(noPhone.count) + " من غير رقم تليفون",
                               why: "من غير رقم مش هيوصلهم كشف، ومش هيقدروا يبعتوا شكوى.",
                               fix: "اكتب أرقامهم.",
                               place: "الضباط"))
        }

        // 7. a man with nothing recorded against his name, whether he has eaten or not
        //
        // A missing record is not a payment. His أساسي الميس is required of him from the day he is
        // on the roll, and الضباط has always called it «ناقص ١٠٠» before he eats anything — so
        // المراقبة naming him only once he had eaten was one screen disagreeing with the roster
        // about the same man and the same 100. He is named here on the unpaid fee alone.
        //
        // The guard is the fee itself: a man whose required أساسي is nothing owes nothing, and
        // flagging him would be a line with no money behind it.
        let accounts = BalanceEngine.accounts(doc)
        for o in doc.officers where FinanceEngine.depositOf(doc, o) <= 0.005
            && FinanceEngine.required(doc, o) > 0.005
            && !SettleEngine.closedByPaidSettle(doc, officerID: o.id) {
            let row = accounts.rows.first { $0.officerID == o.id }
            let used = rd((row?.total ?? 0) - (row?.opening ?? 0))
            let fee = FinanceEngine.required(doc, o)
            let ate = doc.meals.contains { $0.eaters.contains(o.id) }
            let title = ate
                ? o.name + " أكل ومفيش أساسي مسجل باسمه"
                : o.name + " أساسي الميس مش مسجل باسمه"
            let why = ate
                ? "استهلاكه " + NumberText.plain(used) + " جنيه، وأساسي الميس "
                    + NumberText.plain(fee) + " جنيه مش مسجل إنه دفعه، فالحساب بيحمّله الأكل كله."
                : "أساسي الميس " + NumberText.plain(fee) + " جنيه مش مسجل إنه دفعه، والفرق ده مستحق عليه."
            out.append(Finding(id: "depnone:" + o.id,
                               severity: "warn",
                               title: title,
                               why: why,
                               fix: "سجّل اللي دفعه من «الضباط»، أو اكتب صفر لو ما دفعش.",
                               place: "الضباط"))
        }

        // 8. every man whose fee is short of what is required, whether he paid part of it or
        // nothing at all: the total is the whole shortfall on the roll, so it counts the men named
        // one by one above as well. The two answer different questions: who he is, and what it all
        // comes to.
        let short = doc.officers.filter { depositShort(doc, $0) > 0.005 }
        if !short.isEmpty {
            let total = rd(short.reduce(0.0) { $0 + depositShort(doc, $1) })
            out.append(Finding(id: "depshort",
                               severity: "warn",
                               // the total is everything short on the roll, not a remainder after
                               // the men named one by one: its label says so, so it cannot be read
                               // as "and this much more"
                               title: "إجمالي أساسي الميس الناقص على " + officersWord(short.count)
                                   + " (\(NumberText.plain(total)) جنيه)",
                               why: "ده الإجمالي الناقص على الضباط كلهم: اللي دفع جزء واللي ما دفعش حاجة. الفرق ده مستحق عليهم.",
                               fix: "سجّل اللي دفعه كل واحد.",
                               place: "الضباط"))
        }

        // 8. the drawer and the book disagree
        //
        // The cash figure and the book add up the same drawer from the same movements, so on a
        // sound book they are the same number. A difference means a movement landed in one and
        // not the other — a hole in the record, not money that disappeared. This is not the
        // closing equation: that one also takes off what officers still owe, what is sitting in
        // stock and what is out in custody, which is money that has not reached the drawer yet,
        // so it differs from the drawer on a perfectly clean book by design.
        let ledgerEnd = FinanceEngine.ledgerRows(doc, today: today).last?.bal ?? 0
        let drawerGap = rd(FinanceEngine.cash(doc) - ledgerEnd)
        if abs(drawerGap) > 0.5 {
            out.append(Finding(id: "gap",
                               severity: "bad",
                               title: "دفتر الخزنة والكاش فرقهم " + NumberText.plain(abs(drawerGap)) + " جنيه",
                               why: "الاتنين بيحسبوا نفس الخزنة من نفس الحركات، فالمفروض يطلعوا نفس الرقم. الفرق معناه إن حركة مسجلة في واحد منهم ومش في التاني — مش فلوس ضايعة.",
                               fix: "افتح دفتر الخزنة وطابق العهد والمشتريات والدفعات مع الكاش.",
                               place: "دفتر الخزنة"))
        }

        // 9. stock that has gone negative, and a price that jumped between two purchases.
        //
        // These two were the home screen's own row, counted from their own source, so الرئيسية could
        // say «تمام» on one line and «2» on the next about the same review. They belong here with
        // everything else the review holds: one screen, one number, and each one names where it is
        // fixed — a man with seven officers missing a phone still goes to الضباط, where all seven are.
        for line in StockEngine.compute(doc).lines where line.qty < StockEngine.negativeThreshold {
            out.append(Finding(id: "stockneg:" + line.name,
                               severity: "bad",
                               title: "رصيد " + line.name + " سالب",
                               why: NumberText.plain(line.qty) + " " + line.unit
                                   + " — اتصرف أكتر من اللي اتسجل، فالرصيد بقى تحت الصفر.",
                               fix: "سجّل الجرد الفعلي من «المخزون»، أو كمّل المشتريات اللي ناقصة.",
                               place: "المخزون"))
        }
        for row in PurchasesEngine.priceHistory(doc) where row.points.count >= 2 {
            let previous = row.points[row.points.count - 2].unitPrice
            let last = row.points[row.points.count - 1].unitPrice
            if previous > 0 && last / previous > 1.1 {
                let pct = Int(((last / previous) - 1) * 100)
                out.append(Finding(id: "priceup:" + row.item,
                                   severity: "warn",
                                   title: "سعر " + row.item + " زاد من " + NumberText.plain(previous)
                                       + " لـ " + NumberText.plain(last) + " (+" + String(pct) + "%)",
                                   why: "زيادة " + String(pct) + "% بين آخر مشترى واللي قبله، وده بيفرق في تكلفة كل وجبة.",
                                   fix: "لو السعر اتغيّر فعلاً سجّل المشترى الجاي بالسعر الجديد، ولو غلط صلّح السعر من «المشتريات».",
                                   place: "المشتريات"))
            }
        }

        // the «مراجعة الأرقام» checks the web app also folds into this screen. Each one is its own
        // row, with the man, the figure, the why and the fix: a summary line standing in for them
        // said the program had computed one line twice and disagreed with itself, which is not what
        // any of these findings are, and it showed the same problem a second time on one screen.
        // One rule for a duplicate meal, and it is this screen's: the audit's own copy matched on the
        // day, the type and the name alone, so two different meals that happened to share a name came
        // out as a duplicate, and a real duplicate was shown twice — once by each rule. Its id is
        // skipped here and the stricter rule below is the one that stands.
        let known = Set(out.map { $0.id })
        for f in AuditEngine.findings(doc, today: today)
        where !known.contains(f.id) && !f.id.hasPrefix("audit:dup:") {
            out.append(f)
        }

        // bad first, the same order the web app shows
        return out.sorted { a, b in
            if a.severity != b.severity { return a.severity == "bad" }
            return a.id < b.id
        }
    }

    static func officersWord(_ n: Int) -> String {
        if n == 1 { return "ضابط واحد" }
        if n == 2 { return "ضابطين" }
        return "\(n) ضباط"
    }

    /// How many days the current period has been open.
    ///
    /// الأيام بتتحسب تقويمية: من أول يوم لآخر يوم، مش بضرب ساعات في ٨٦٤٠٠. القسمة على ٨٦٤٠٠
    /// كانت بتعدّ اليوم اللي فيه تغيير توقيت ٢٣ ساعة فيطلع صفر، والفترة اللي فتحت امبارح
    /// كانت بتفضل «من ٠ يوم» لحد ما تعدّي ٢٤ ساعة كاملة، فتنبيه الفترة المفتوحة يتأخر يوم.
    /// `MonitorView` بيحسبها بنفس الطريقة، فالاتنين بقوا بيقولوا نفس الرقم.
    static func openDays(_ doc: BattalionData, today: String, calendar: Calendar = .current) -> Int {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = calendar.timeZone
        f.dateFormat = "yyyy-MM-dd"
        let start = doc.perStart.isEmpty ? today : doc.perStart
        guard let a = f.date(from: start), let b = f.date(from: today) else { return 0 }
        let days = calendar.dateComponents([.day],
                                           from: calendar.startOfDay(for: a),
                                           to: calendar.startOfDay(for: b)).day ?? 0
        return max(0, days)
    }

    /// The line under the header on the manager's home card.
    static func headline(_ findings: [Finding]) -> String {
        guard let first = findings.first else { return "مفيش حاجة محتاجة انتباهك." }
        if findings.count == 1 { return first.title }
        return first.title + "، و\(findings.count - 1) غيرها"
    }
}
