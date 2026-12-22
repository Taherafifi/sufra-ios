import Foundation

/// الشهر المقفول بعد القفل: **قراءة فقط** أول ما الفترة الجديدة يبقى فيها نشاط، والفتح **بتحذير
/// بيسمّي النشاط** بالأعداد والمبالغ قبل أي تغيير.
///
/// - العدّاد (`activity`) هو نفسه اللي `MonthCloseEngine.periodActivity` بيرجّعه، بس بالاسم
///   والمبلغ: الوجبات والتحصيلات والسدادات بتتفلتر بالفترة (`p`) واليوم (`perStart`) زي أخواتها،
///   فسطر يوم القفل لوحده ما بيبررش قفل تاني (F-BRK-29).
/// - البوابة (`closedMonthWriteProblem`) بتقارن المستند قبل الكتابة وبعدها: أي صف **جديد** مؤرخ
///   في الشهر المقفول بيترفض بالاسم قبل أي دفع.
///
/// المرجع: ورقة القرارات `#exkzxk` بند ٣ (المعتمد `#rrftal`)، وبريف التنفيذ `#ixen27`.
enum MonthCloseGate {

    struct Activity {
        var meals = 0
        var pays = 0
        var settles = 0
        var others = 0
        var mealTotal = 0.0
        var payTotal = 0.0
        var settleTotal = 0.0
        var total: Int { meals + pays + settles + others }
    }

    /// نشاط الفترة الجديدة: اللي الفتح هيمسحه. نفس قاعدة `periodActivity` بالحرف.
    static func activity(_ doc: BattalionData) -> Activity {
        func inPeriod(_ per: Double) -> Bool { abs(per - doc.per) < 0.001 }
        func afterStart(_ day: String) -> Bool { doc.perStart.isEmpty || day >= doc.perStart }
        var a = Activity()
        for meal in doc.meals where inPeriod(meal.per) && afterStart(meal.date) {
            a.meals += 1
            a.mealTotal += meal.total
        }
        for pay in doc.pays where afterStart(pay.d) {
            a.pays += 1
            a.payTotal += pay.amount
        }
        for settle in doc.settles where afterStart(settle.d) {
            a.settles += 1
            a.settleTotal += settle.net
        }
        a.others += doc.deposits.filter { afterStart($0.d) }.count
        a.others += doc.days.filter { afterStart($0.d) }.count
        a.others += doc.custodies.filter { inPeriod($0.per) }.count
        a.others += doc.spends.filter { inPeriod($0.per) }.count
        a.others += doc.buys.filter { inPeriod($0.per) }.count
        a.others += doc.issues.filter { inPeriod($0.per) }.count
        a.others += doc.waste.filter { inPeriod($0.per) }.count
        return a
    }

    /// جملة التحذير اللي بتسمّي النشاط بالأعداد والمبالغ، أو nil لما مفيش نشاط.
    static func reopenWarning(_ doc: BattalionData) -> String? {
        let a = activity(doc)
        guard a.total > 0 else { return nil }
        var parts: [String] = []
        if a.meals > 0 {
            parts.append(count(a.meals, one: "وجبة واحدة", two: "وجبتين", few: "وجبات", many: "وجبة")
                + " بـ" + NumberText.plain(a.mealTotal) + " جنيه")
        }
        if a.pays > 0 {
            parts.append(count(a.pays, one: "سداد واحد", two: "سدادين", few: "سدادات", many: "سداد")
                + " بـ" + NumberText.plain(a.payTotal) + " جنيه")
        }
        if a.settles > 0 {
            parts.append(count(a.settles, one: "تسوية واحدة", two: "تسويتين", few: "تسويات", many: "تسوية")
                + " بـ" + NumberText.plain(a.settleTotal) + " جنيه")
        }
        if a.others > 0 {
            parts.append(count(a.others, one: "حركة واحدة", two: "حركتين", few: "حركات", many: "حركة")
                + " تانية")
        }
        return "الفترة الجديدة فيها نشاط: " + parts.joined(separator: "، ")
            + ". فتح الشهر هيمسحه كله ويرجّع الشهر اللي قبل القفل زي ما كان. "
            + "لو موافق، اضغط تاني — ومن غير موافقة مفيش حاجة بتتغيّر."
    }

    private static func count(_ n: Int, one: String, two: String, few: String, many: String) -> String {
        let figure = NumberText.plain(Double(n))
        switch n {
        case 1: return one
        case 2: return two
        case 3...10: return figure + " " + few
        default: return figure + " " + many
        }
    }

    /// الشهر اللي اتقفل، وفترته: أي **تغيير** في صف مؤرخ فيه بيترفض قبل الدفع — صف جديد أو صف
    /// قائم اتعدّل، في أي مصفوفة مؤرخة.
    ///
    /// - الكتابة اللي **بتفك القفل** (فتح الشهر) مش داخلة هنا: الفتح هو اللي بيرجّع صفوف الشهر،
    ///   ولو البوابة حكمت عليه كان الفتح نفسه اتمنع.
    /// - **`perStart` فاضي:** صف مؤرخ بيوم ومالوش فترة ماينفعش نقول إنه مش من الشهر المقفول،
    ///   فبيترفض بالاسم — أحسن من إنه يعدّي من غير ما حد يشوفه.
    static func closedMonthWriteProblem(before: [String: Any], after: [String: Any]) -> String? {
        // الفتح بيفك القفل: مفيش بوابة على كتابة بتفكّه
        guard MonthCloseEngine.isLocked(after) else { return nil }
        guard let closed = MonthCloseEngine.closedMonth(after) ?? MonthCloseEngine.closedMonth(before)
        else { return nil }
        let start = (after["perStart"] as? String) ?? (before["perStart"] as? String) ?? ""
        let open = (after["per"] as? Double) ?? (before["per"] as? Double) ?? 0
        func closedPeriod(_ row: [String: Any]) -> Bool {
            let per = (row["p"] as? Double) ?? (row["per"] as? Double) ?? 0
            if per > 0 { return abs(per - closed.per) < 0.001 && abs(per - open) > 0.001 }
            let day = (row["d"] as? String) ?? (row["date"] as? String) ?? ""
            guard !day.isEmpty else { return false }
            // مفيش بداية فترة مسجّلة: اليوم لوحده مايثبتش حاجة، والسطر بيترفض
            guard !start.isEmpty else { return true }
            return day < start
        }
        // كل مصفوفة في المستند بتحمل تاريخ أو فترة
        let lists = ["meals", "sp", "buys", "pays", "settle", "cl", "custodies",
                     "iss", "waste", "days", "deps"]
        for key in lists {
            var old: [String: [String: Any]] = [:]
            for row in DocRows.read(before, key).rows {
                if let id = row["id"] as? String, !id.isEmpty { old[id] = row }
            }
            for row in DocRows.read(after, key).rows {
                let id = (row["id"] as? String) ?? ""
                if !id.isEmpty, let was = old[id], sameRow(was, row) { continue }
                guard closedPeriod(row) else { continue }
                return "السطر ده مؤرخ في " + closed.label + " اللي اتقفل، والشهر المقفول قراءة فقط. "
                    + "افتح الشهر الأول لو لازم يتكتب."
            }
        }
        return nil
    }

    /// الصف زي ما هو؟ (نفس المحتوى بالحرف) — عشان تعديل صف قائم ما يعدّيش من البوابة.
    private static func sameRow(_ a: [String: Any], _ b: [String: Any]) -> Bool {
        guard let x = try? JSONSerialization.data(withJSONObject: a, options: [.sortedKeys]),
              let y = try? JSONSerialization.data(withJSONObject: b, options: [.sortedKeys])
        else { return false }
        return x == y
    }
}
