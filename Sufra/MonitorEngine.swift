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

/// Port of the checks the web app runs by itself (monChecks). The web app can
/// also apply a fix with the manager's approval; the native screen shows the
/// finding and the suggested fix, and the apply step is not wired yet.
enum MonitorEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// What an officer still owes of the mess deposit: reqOf(o) − dep(o).
    static func depositShort(_ doc: BattalionData, _ o: Officer) -> Double {
        max(0, rd(FinanceEngine.required(doc, o) - FinanceEngine.depositOf(doc, o)))
    }

    static func findings(_ doc: BattalionData, today: String) -> [Finding] {
        var out: [Finding] = []

        // 1. meals still carrying a gas cylinder that is closed or gone
        let cylinders = Dictionary(uniqueKeysWithValues: doc.gasCylinders.map { ($0.id, $0) })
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
                               fix: "اقفل الشهر من الإعدادات لما تخلّص.",
                               place: "الإعدادات"))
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

        // 7. officers who have not paid the mess deposit in full
        let short = doc.officers.filter { depositShort(doc, $0) > 0.005 }
        if !short.isEmpty {
            let total = rd(short.reduce(0.0) { $0 + depositShort(doc, $1) })
            out.append(Finding(id: "depshort",
                               severity: "warn",
                               title: "أساسي الميس ناقص على " + officersWord(short.count)
                                   + " (\(NumberText.plain(total)) جنيه)",
                               why: "الضباط دول لسه ما دفعوش أساسي الميس كامل، والفرق ده مستحق عليهم.",
                               fix: "سجّل اللي دفعه كل واحد.",
                               place: "الضباط"))
        }

        // 8. the drawer and the closing equation disagree
        //
        // Both work out the same drawer in two different ways: the book adds up every movement
        // that was recorded, the equation starts from what came in and takes off what turned
        // into stock, incidentals and custody. A difference means a movement was recorded on
        // one side and not the other — it is not money that disappeared.
        // Like for like: the drawer as the book adds it up, against the drawer the cash
        // figure states. Both are built from the same movements, so a difference means a
        // movement landed in one and not the other. Comparing the cash figure with the
        // obligations equation would be comparing two different quantities — that equation
        // takes off what officers still owe and what is sitting in stock, which is money
        // that has not reached the drawer yet, so it disagrees on a perfectly clean book.
        let ledgerEnd = FinanceEngine.ledgerRows(doc, today: today).last?.bal ?? 0
        let drawerGap = rd(FinanceEngine.cash(doc) - ledgerEnd)
        if abs(drawerGap) > 0.5 {
            // what the difference can be pinned on: a meal ingredient that was charged to the
            // officers while its own purchase or issue was never written down
            let bought = Set(doc.buys.filter { $0.per == doc.per }.map { $0.item })
            let issued = Set(doc.issues.filter { $0.per == doc.per }.map { $0.item })
            var missingBuy: Set<String> = []
            var missingIssue: Set<String> = []
            for meal in doc.meals {
                for ing in meal.ings where !ing.n.isEmpty {
                    if ing.s == "i" {
                        if !issued.contains(ing.n) { missingIssue.insert(ing.n) }
                    } else if ing.s == "b" {
                        if !bought.contains(ing.n) { missingBuy.insert(ing.n) }
                    }
                }
            }
            let names = Array(missingIssue).sorted() + Array(missingBuy).sorted()
            if let first = names.first {
                let fromIssue = missingIssue.contains(first)
                out.append(Finding(id: "gap",
                                   severity: "bad",
                                   title: "دفتر الخزنة ومعادلة التقفيل فرقهم " + NumberText.plain(abs(drawerGap)) + " جنيه",
                                   why: "الفرق كله من وجبات فيها مكونات مسجلة في الوجبة ومش مسجلة في "
                                       + (fromIssue ? "الصرف" : "المشتريات") + " (" + names.joined(separator: "، ")
                                       + "): التكلفة اتحسبت على الضباط والفلوس ما خرجتش من الخزنة في الدفتر. مش فلوس ضايعة.",
                                   fix: "سجّل " + (fromIssue ? "صرف" : "مشتريات") + " «" + first
                                       + "» بالكمية والسعر، والفرق يتقفل.",
                                   place: fromIssue ? "الصرف" : "المشتريات"))
            } else {
                out.append(Finding(id: "gap",
                                   severity: "bad",
                                   title: "دفتر الخزنة ومعادلة التقفيل فرقهم " + NumberText.plain(abs(drawerGap)) + " جنيه",
                                   why: "الاتنين بيحسبوا نفس الخزنة بطريقتين: الدفتر بيجمع كل حركة اتسجلت، والمعادلة بتحسب اللي دخل ناقص اللي اتحوّل بضاعة ونثريات وعهد. الفرق معناه حركة مسجلة في طرف ومش في التاني — مش فلوس ضايعة.",
                                   fix: drawerGap < 0
                                       ? "هسجل الفرق عجز على الاسم اللي تختاره، فيبقى طرفي التقفيل متساويين. مفيش فلوس بتتحرك من الخزنة."
                                       : "افتح دفتر الخزنة وطابق الحركات مع بنود المعادلة.",
                                   place: "دفتر الخزنة"))
            }
        }

        // 9. the audit itself disagrees about a line
        let auditBad = AuditEngine.findings(doc, today: today).filter { $0.severity == "bad" }
        if !auditBad.isEmpty {
            let names = auditBad.prefix(3).map { $0.title }.joined(separator: "، ")
            out.append(Finding(id: "eq",
                               severity: "bad",
                               title: "\(auditBad.count) بند في مراجعة الأرقام مش متسق",
                               why: "البرنامج بيحسب نفس البند مرتين وبيطلع رقمين مختلفين: " + names + ".",
                               fix: "افتح مراجعة الأرقام وشوف الفرق في كل بند.",
                               place: "مراجعة الأرقام"))
        }

        // the «مراجعة الأرقام» checks the web app also folds into this screen
        let known = Set(out.map { $0.id })
        for f in AuditEngine.findings(doc, today: today) where !known.contains(f.id) {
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
    static func openDays(_ doc: BattalionData, today: String) -> Int {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        let start = doc.perStart.isEmpty ? today : doc.perStart
        guard let a = f.date(from: start), let b = f.date(from: today) else { return 0 }
        return max(0, Int(b.timeIntervalSince(a) / 86400))
    }

    /// The line under the header on the manager's home card.
    static func headline(_ findings: [Finding]) -> String {
        guard let first = findings.first else { return "مفيش حاجة محتاجة انتباهك." }
        if findings.count == 1 { return first.title }
        return first.title + "، و\(findings.count - 1) غيرها"
    }
}
