import Foundation

/// The «مراجعة الأرقام» checks the web app runs (checks(), index.html:2742),
/// limited to the ones this app can compute from the document it already reads.
/// Each finding carries the same wording the web app shows.
enum AuditEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// A name a person can read. An empty one used to leave a blank where the name goes, so a
    /// finding about a row with no name said «سداد زيادة لـ  بمقدار …» and read as a fault in the
    /// screen rather than in the row.
    private static func named(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "من غير اسم" : t
    }

    static func findings(_ doc: BattalionData, today: String) -> [Finding] {
        var out: [Finding] = []
        let stock = StockEngine.compute(doc)
        let accounts = BalanceEngine.accounts(doc)
        let debts = BalanceEngine.debts(doc)

        // meals with nobody eating them
        for m in doc.meals where m.eaters.isEmpty && !m.sub {
            out.append(Finding(id: "audit:eaters:" + m.id,
                               severity: "bad",
                               title: "وجبة \(m.name) (\(m.date.isEmpty ? "بدون تاريخ" : HomeEngine.dayLabel(m.date))) من غير آكلين",
                               why: "الوجبة مسجلة ومحدش محسوب عليها، فتكلفتها واقعة على الميس لوحده.",
                               fix: "افتح الوجبة وحدّد مين أكل.",
                               place: "الوجبات"))
        }

        // meals with no date
        for m in doc.meals where m.date.trimmingCharacters(in: .whitespaces).isEmpty {
            out.append(Finding(id: "audit:date:" + m.id,
                               severity: "bad",
                               title: "وجبة \(m.name) من غير تاريخ",
                               why: "من غير تاريخ مش بتدخل في يوم ولا في تقفيل الشهر.",
                               fix: "افتح الوجبة وحدّد تاريخها.",
                               place: "الوجبات"))
        }

        // the same meal written twice (day, type, name)
        var seen = Set<String>()
        for m in doc.meals {
            let key = m.date + "|" + m.t + "|" + m.name
            if seen.contains(key) {
                out.append(Finding(id: "audit:dup:" + m.id,
                                   severity: "warn",
                                   title: "وجبة مكررة: \(m.name) (\(HomeEngine.dayLabel(m.date)))",
                                   why: "نفس اليوم ونفس النوع ونفس الاسم — أغلب الظن اتسجلت مرتين.",
                                   fix: "راجع الوجبات.",
                                   place: "الوجبات"))
            }
            seen.insert(key)
        }

        // a stock item gone negative
        for line in stock.lines where line.qty < StockEngine.negativeThreshold {
            out.append(Finding(id: "audit:neg:" + line.name,
                               severity: "bad",
                               title: "رصيد \(line.name) سالب (\(NumberText.plain(line.qty)) \(line.unit)): اتصرف أكتر من اللي اتسجل",
                               why: "اتصرف من الصنف أكتر من اللي اتسجل، فالرصيد بالسالب وقيمة المخزون غلط.",
                               fix: "راجع المشتريات والصرف للصنف.",
                               place: "المخزون"))
        }

        // the same item bought in units that cannot be converted
        var unitsByItem: [String: [String]] = [:]
        var itemOrder: [String] = []
        // only what actually becomes stock: a sundry line or a gas cylinder is not a stock item
        // (`StockEngine` skips the same two), so its unit cannot "confuse the stock" and the check
        // must not name it.
        for b in doc.buys where b.k != "m" && b.k != "gas" {
            if unitsByItem[b.item] == nil { itemOrder.append(b.item) }
            if !(unitsByItem[b.item] ?? []).contains(b.unit) {
                unitsByItem[b.item, default: []].append(b.unit)
            }
        }
        for item in itemOrder {
            let units = unitsByItem[item] ?? []
            guard let base = units.first else { continue }
            if units.contains(where: { !PurchasesEngine.canConvert($0, base) }) {
                out.append(Finding(id: "audit:units:" + item,
                                   severity: "warn",
                                   title: "الصنف \(item) اتسجل بوحدات مش قابلة للتحويل (\(units.joined(separator: "، "))): ده بيلخبط المخزون",
                                   why: "الوحدات مش قابلة للتحويل، فالمخزون بيتحسب غلط.",
                                   fix: "راجع وحدات المشتريات للصنف.",
                                   place: "المشتريات"))
            }
        }

        // a supplier paid more than he is owed
        for (who, amount) in debts where amount < -0.005 {
            out.append(Finding(id: "audit:over:" + named(who),
                               severity: "warn",
                               title: "سداد زيادة لـ \(named(who)) بمقدار \(NumberText.plain(-amount))",
                               why: "دفعت أكتر من المستحق، والزيادة مش محسوبة في مكانها.",
                               fix: "راجع السداد.",
                               place: "الموردين"))
        }

        // a fee the books treat as paid with nothing in the drawer behind it: the settle acts on it as
        // money the mess is holding, and the box never received it. Two readings of the same figure
        // disagreeing silently is the worst of both — so the man and his amount are named.
        for o in doc.officers {
            let fee = FinanceEngine.feePaid(doc, o)
            guard fee > 0.005 else { continue }
            // a cash deposit row, folded or not, is money that reached the box: folded only means it
            // sits inside المرحّل now
            if FinanceEngine.depositSum(doc, o.id, cashOnly: true, unfolded: false) > 0.005 { continue }
            out.append(Finding(id: "audit:feeindrawer:" + o.id,
                               severity: "bad",
                               title: "أساسي الميس لـ \(named(o.name)) \(NumberText.plain(fee)) جنيه مسجّل مدفوع ومفيش إيداع في الخزنة",
                               why: "الحساب والتصفية بيقرّوا إنه دفع أساسي الميس، والخزنة ما استلمتش المبلغ: مفيش سطر إيداع نقدي بيه. الفلوس دي بتتخصم من حسابه من غير ما تكون دخلت الخزنة.",
                               fix: "سجّل الإيداع النقدي من «الضباط» ← «اللي دفعه»، أو رجّع المبلغ لصفر لو ما دفعش.",
                               place: "الضباط"))
        }

        // custody: the mess owes the person
        // the same name set the card uses, so a man who paid for a purchase out of his own
        // pocket is named here too and the audit cannot disagree with the row it is auditing
        for who in BalanceEngine.custodyNames(doc).sorted() {
            let balance = BalanceEngine.custodyBalance(doc, who)
            if balance < -0.005 {
                out.append(Finding(id: "audit:custody:" + who,
                                   severity: "warn",
                                   title: "العهدة: الميس مديون لـ \(named(who)) بمبلغ \(NumberText.plain(-balance))",
                                   why: "الميس مديون للمسؤول، والفرق ده لازم يتقفل.",
                                   fix: "راجع العهدة.",
                                   place: "الموردين"))
            }
        }

        // indirect costs with nothing to spread them over
        if accounts.indirectTotal > 0.005 && accounts.portions == 0 {
            out.append(Finding(id: "audit:indirect",
                               severity: "bad",
                               title: "فيه نثريات \(NumberText.plain(accounts.indirectTotal)) لسه ما اتوزعتش لأن مفيش وجبات مسجلة",
                               why: "فيه نثريات مش متوزعة لأن مفيش وجبات، فمش محسوبة على حد.",
                               fix: "سجّل وجبة عشان تتوزع.",
                               place: "الوجبات"))
        }

        // a payment bigger than what the man owed at that moment: the one that took him past
        // his whole charge for the period, with how much it took him past by
        for row in accounts.rows {
            let payments = doc.pays.enumerated()
                .filter { $0.element.officer == row.officerID }
                .sorted { a, b in
                    if a.element.d == b.element.d { return a.offset < b.offset }
                    return a.element.d < b.element.d
                }
            var paid = 0.0
            for (_, p) in payments {
                paid += p.amount
                let over = paid - row.total
                if over > 0.005 {
                    out.append(Finding(id: "audit:payover:" + row.officerID,
                                       severity: "warn",
                                       title: "دفعة \(NumberText.plain(p.amount)) لـ \(named(row.name)) في \(p.d.isEmpty ? "بدون تاريخ" : HomeEngine.dayLabel(p.d)) تخرجه عن حسابه: دفع \(NumberText.plain(paid)) وهو عليه \(NumberText.plain(row.total))",
                                       why: "المدفوع منه أكتر من اللي عليه في الفترة، والزيادة \(NumberText.plain(over)) مش محسوبة في مكانها.",
                                       fix: "راجع الدفعات في التحصيل.",
                                       place: "التحصيل"))
                    break
                }
            }
        }

        // the same payment written twice: same man, same amount, same day. Both rows count in
        // his balance, so nothing else on any screen says a word about it.
        var paymentSeen: [String: Int] = [:]
        for p in doc.pays {
            let key = p.officer + "|" + String(Int((p.amount * 100).rounded())) + "|" + p.d
            let times = (paymentSeen[key] ?? 0) + 1
            paymentSeen[key] = times
            if times == 2 {
                out.append(Finding(id: "audit:paydup:" + key,
                                   severity: "warn",
                                   title: "دفعة مكررة: \(named(FinanceEngine.payName(doc, p))) دفع \(NumberText.plain(p.amount)) مرتين في \(p.d.isEmpty ? "نفس اليوم" : HomeEngine.dayLabel(p.d))",
                                   why: "نفس الضابط ونفس المبلغ ونفس اليوم — أغلب الظن الدفعة اتسجلت مرتين، والاتنين محسوبين في حسابه.",
                                   fix: "راجع الدفعات في التحصيل.",
                                   place: "التحصيل"))
            }
        }

        // a purchase dated outside the open period: before it started, or after today
        for b in doc.buys where b.per == doc.per && !b.d.isEmpty {
            if !doc.perStart.isEmpty && b.d < doc.perStart {
                out.append(Finding(id: "audit:outperiod:" + b.id,
                                   severity: "warn",
                                   title: "مشتريات \(b.item) بتاريخ \(HomeEngine.dayLabel(b.d)) قبل بداية الفترة (\(HomeEngine.dayLabel(doc.perStart)))",
                                   why: "المشتريات دي محسوبة على الفترة دي وتاريخها في فترة تانية، فمصروف الشهر غلط.",
                                   fix: "راجع تاريخ المشتريات.",
                                   place: "المشتريات"))
            } else if b.d > today {
                out.append(Finding(id: "audit:future:" + b.id,
                                   severity: "warn",
                                   title: "مشتريات \(b.item) بتاريخ \(HomeEngine.dayLabel(b.d)) بعد النهارده (\(HomeEngine.dayLabel(today)))",
                                   why: "تاريخ في المستقبل، فالمصروف بيتحسب قبل ما يحصل.",
                                   fix: "راجع تاريخ المشتريات.",
                                   place: "المشتريات"))
            }
        }

        // the same officer on the same meal twice: he is charged for it twice
        for m in doc.meals {
            var seenEaters = Set<String>()
            for id in m.eaters where !seenEaters.insert(id).inserted {
                let onRoll = FinanceEngine.officerName(doc, id)
                let name = onRoll.isEmpty ? "ضابط مش في القايمة" : onRoll
                out.append(Finding(id: "audit:eaterdup:" + m.id + ":" + id,
                                   severity: "warn",
                                   title: "\(named(name)) متسجل مرتين في وجبة \(m.name) (\(m.date.isEmpty ? "بدون تاريخ" : HomeEngine.dayLabel(m.date))): بيتحاسب على الوجبة مرتين",
                                   why: "الاسم مكرر في الآكلين، فنصيبه من الوجبة بيتحسب مرتين.",
                                   fix: "افتح الوجبة وشيل التكرار.",
                                   place: "الوجبات"))
            }
        }

        // more than one cylinder in the same month
        let cylinders = doc.buys.filter { $0.k == "gas" && $0.per == doc.per }
        if cylinders.count > 1 {
            out.append(Finding(id: "audit:cylinders",
                               severity: "warn",
                               title: "\(cylinders.count) أنابيب غاز في الشهر الواحد",
                               why: "الغاز بيتوزع على الوجبات من أنبوبة واحدة، وأكتر من أنبوبة في شهر واحد معناه إما أنبوبة اتسجلت مرتين أو الغاز اتوزع على وجبتين.",
                               fix: "راجع مشتريات الغاز والتوزيع.",
                               place: "المشتريات"))
        }

        // the counted drawer against what the books expected at the moment it was counted
        let recon = BalanceEngine.recon(doc, stockValue: stock.totalValue)
        if let day = doc.days.first(where: { $0.d == today }), let counted = day.cnt {
            // The count and the expected figure have to be the same moment. A receipt, a payment
            // or a settle after the count moves the drawer, and comparing the saved count against
            // the drawer as it stands now turned every one of them into a shortage he had to
            // chase — which is how an audit teaches a man to stop reading it. The record carries
            // `exp` from the moment the count was taken; only a row written before that existed
            // falls back to today's figure.
            let expected = day.exp ?? recon.expectedCash
            let diff = rd(counted - expected)
            // a gap the close already put on somebody is explained, not open: the count was short
            // and the rows say who carried it
            let allocated = abs(day.dg ?? 0) >= 0.5
            if abs(diff) >= 0.5 && !allocated {
                out.append(Finding(id: "audit:count",
                                   severity: "bad",
                                   title: (diff < 0 ? "عجز " : "زيادة ") + NumberText.plain(abs(diff)) + " في تقفيل الميس",
                                   why: "العدّ الفعلي للخزنة مختلف عن اللي كانت الكتب متوقّعاه وقت العدّ.",
                                   fix: "راجع الجرد واكتب العدّ الصح.",
                                   place: "تقفيل اليوم"))
            }
        }

        return out
    }
}

// MARK: - الفحوص السبعة

extension AuditEngine {

    /// One of the seven checks the panel names. Each carries the finding ids that belong to it, so a
    /// card can say «متسق» or name what it found without the screen knowing any of the rules.
    struct Check {
        let id: String
        let title: String
        let why: String
        let prefixes: [String]
    }

    /// The seven, in the panel's order and with the panel's words.
    static let checks: [Check] = [
        Check(id: "drawer", title: "رصيد الخزنة بيطابق حركاتها",
              why: "كل مبلغ دخل أو خرج له سطر، وأساسي الميس المسجّل مدفوع لازم يكون في الدرج",
              prefixes: ["audit:feeindrawer", "audit:count"]),
        Check(id: "officers", title: "مجموع مستحقات الضباط",
              why: "دفعة أكبر من حسابه أو مكررة تخلي مجموعه ما يطابقش سطوره",
              prefixes: ["audit:payover", "audit:paydup", "audit:eaterdup", "audit:custody"]),
        Check(id: "stock", title: "المخزون مفيشوش كميات سالبة",
              why: "كمية سالبة معناها اتصرف أكتر من اللي اتسجل، أو وحدات مش قابلة للتحويل",
              prefixes: ["audit:neg", "audit:units"]),
        Check(id: "meals", title: "الوجبات مربوطة ببضاعة موجودين",
              why: "وجبة من غير آكلين أو من غير تاريخ ما بتحمّلش تكلفتها على حد",
              prefixes: ["audit:eaters", "audit:date", "audit:dup", "audit:outperiod", "audit:future"]),
        Check(id: "gas", title: "الغاز متوزع بالكامل",
              why: "أكتر من أنبوبة في الشهر أو توزيع ناقص يخلي حصة الغاز مش مظبوطة",
              prefixes: ["audit:cylinders"]),
        Check(id: "suppliers", title: "الموردين ومستحقاتهم",
              why: "سداد زيادة بيحوّل دين المورد لرصيد سالب ما بيظهرش في قايمة المستحق",
              prefixes: ["audit:over"]),
        Check(id: "incidentals", title: "النثريات محسوبة صح",
              why: "نثريات مش متوزعة على وجبات بتقع كلها على الميس",
              prefixes: ["audit:indirect"])
    ]

    /// A check with what it found. `ok` is the whole state the screen needs: a check that found
    /// nothing is a green card, one that found something names the findings inside it.
    struct CheckState: Identifiable {
        let check: Check
        let findings: [Finding]
        var id: String { check.id }
        var ok: Bool { findings.isEmpty }
    }

    static func checkStates(_ doc: BattalionData, today: String) -> [CheckState] {
        let all = findings(doc, today: today)
        return checks.map { check in
            let mine = all.filter { finding in
                check.prefixes.contains { finding.id.hasPrefix($0) }
            }
            return CheckState(check: check, findings: mine)
        }
    }
}

// MARK: - ١٣١ و١٣٢: كلام اللوحة ووقت آخر فحص

extension AuditEngine {

    /// ١٣١ — سطر اللوحة التاني. كان جملة ثابتة («الفحص ما لقاش ملاحظات محتاجة انتباهك») مطبوعة
    /// تحت عنوان بيقول العكس، فشاشة فيها اختلافات كانت بتطمّن. العنوان والسطر بقوا من مكان واحد.
    static func heroLines(brokenChecks: Int, findings: Int) -> (title: String, subtitle: String) {
        guard findings > 0 else {
            return ("كل الأرقام متسقة", "الفحص ما لقاش ملاحظات محتاجة انتباهك")
        }
        let notes = findings == 1 ? "ملاحظة واحدة" : "\(findings) ملاحظة"
        // ١٦٣ — الفحوص السبعة سليمة والملاحظات جاية من المراقبة: الشاشة ماينفعش تقول «كل الأرقام
        // متسقة» والمراقبة عندها حاجة.
        if brokenChecks == 0 {
            return ("في " + notes + " من المراقبة",
                    "الفحوص السبعة كلها سليمة، والملاحظات جاية من المراقبة — التفاصيل تحت")
        }
        let checks = brokenChecks == 1 ? "فحص واحد فيه اختلاف" : "\(brokenChecks) فحوص فيهم اختلاف"
        return ("في " + checks, "الفحص لقى " + notes + " — التفاصيل تحت")
    }

    /// ١٣٢ — المفتاح اللي بيتحفظ فيه وقت آخر فحص على الجهاز ده.
    static let lastRunKey = "sufra.audit.lastRun"

    /// ١٣٢ — «آخر فحص» كان لابل من غير وقت خالص. الوقت بيتسجل أول ما الشاشة تفتح أو لما يدوس
    /// «إعادة الفحص»، والسطر بيقول امتى كان، والنهاردة وأمس بأسمائهم.
    static func lastRunText(_ epoch: Double?, now: Date, calendar: Calendar = .current) -> String {
        guard let epoch, epoch > 0 else { return "لسه ما اتعملش فحص على الجهاز ده" }
        let date = Date(timeIntervalSince1970: epoch)
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_EG")
        f.calendar = calendar
        f.dateFormat = "h:mm a"
        let time = f.string(from: date)
        if calendar.isDate(date, inSameDayAs: now) { return "النهاردة " + time }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "أمس " + time
        }
        f.dateFormat = "d MMMM · h:mm a"
        return f.string(from: date)
    }
}
