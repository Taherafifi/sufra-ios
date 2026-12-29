import Foundation

/// الشهر المقفول بعد القفل: **قراءة فقط** أول ما الفترة الجديدة يبقى فيها نشاط، والفتح **بتحذير
/// بيسمّي النشاط** بالأعداد والمبالغ قبل أي تغيير.
///
/// - العدّاد (`activity`) هو نفسه اللي `MonthCloseEngine.periodActivity` بيرجّعه، بس بالاسم
///   والمبلغ: الوجبات والتحصيلات والسدادات بتتفلتر بالفترة (`p`) واليوم (`perStart`) زي أخواتها،
///   فسطر يوم القفل لوحده ما بيبررش قفل تاني (F-BRK-29).
/// - البوابة (`closedMonthWriteProblem`) بتقارن المستند قبل الكتابة وبعدها: أي **تغيير** في صف
///   مؤرخ في الشهر المقفول (جديد أو معدّل أو مشال) بيترفض بالاسم قبل أي دفع — والغلق نفسه برّه
///   البوابة، لأنه هو اللي بيرحّل الشهر ويكتب فيه بالأمر (`arch` و`months`).
///
/// المرجع: ورقة القرارات `#exkzxk` بند ٣ (المعتمد `#rrftal`)، وبريف التنفيذ `#ixen27`.
enum MonthCloseGate {

    /// جملة الرفض الواحدة، للتطبيق وللسيرفر: الحارس على الطاولة بيرمي `closed_month_readonly`
    /// (`2026-12-29_closed_month_guard.sql`) والعميل بيقرا الاسم ده ويقول نفس الجملة.
    static let readOnlyNote = "الشهر المقفول قراءة فقط. افتح الشهر الأول لو لازم يتكتب."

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

    /// الشهر اللي اتقفل، وفترته: أي **تغيير** في صف مؤرخ فيه بيترفض قبل الدفع — صف جديد، أو صف
    /// قائم اتعدّل، أو صف اتشال — في **أي** مصفوفة صفوف في المستند، مش في قايمة أسماء ثابتة.
    ///
    /// - **الغلق نفسه برّه البوابة** (`locked` بيتحول من false لـtrue): الغلق هو اللي بيرحّل الشهر،
    ///   وبيكتب `arch` و`months` صفوف مؤرخة في الشهر المقفول **بالقصد**، ويفرّغ `meals` و`pays`
    ///   و`settle` و`odue`. حكم البوابة على الغلق كان بيرفض الغلق نفسه — العيب المسجّل في `#zxt1cx`.
    /// - **الفتح** (`locked` بيتشال) برضه برّه البوابة: هو اللي بيرجّع صفوف الشهر.
    /// - **الصفوف اللي بلا `id`** (`deps` و`days` و`odue` و`offGone`): المطابقة كانت بالـ`id` بس،
    ///   فكانت بتتحسب جديدة كل مرة — وكل دفع بعد القفل كان بيترفض، وزرار القفل كمان. دلوقتي:
    ///   بالـ`id` لو موجود، وبمحتوى السطر بالحرف لو مش موجود.
    /// - **سطر التصحيح** (`MonthCorrection`) هو الطريقة المعتمدة الوحيدة للكتابة في شهر مقفول،
    ///   فبيعدّي بالاسم (وسمه: `why` غير فاضي في `odue` و`offGone`) — مش لأن المصفوفة مش في القايمة.
    /// - **`perStart` فاضي:** صف مؤرخ بيوم ومالوش فترة ماينفعش نقول إنه مش من الشهر المقفول،
    ///   فبيترفض بالاسم — أحسن من إنه يعدّي من غير ما حد يشوفه.
    static func closedMonthWriteProblem(before: [String: Any], after: [String: Any]) -> String? {
        // الفتح بيفك القفل: مفيش بوابة على كتابة بتفكّه
        guard MonthCloseEngine.isLocked(after) else { return nil }
        // الغلق نفسه: المستند كان مفتوح وبقى مقفول — ده اللي بيرحّل الشهر، مش كتابة جوّاه
        guard MonthCloseEngine.isLocked(before) else { return nil }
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
        let refused = readOnlyNote
        // كل مصفوفة صفوف في المستند — من غير قايمة أسماء، فما فيش مصفوفة بتفلت
        for key in rowKeys(before, after) {
            let oldRows = DocRows.read(before, key).rows
            let newRows = DocRows.read(after, key).rows
            var oldByID: [String: [String: Any]] = [:]
            var oldCount: [String: Int] = [:]
            for row in oldRows {
                if let id = row["id"] as? String, !id.isEmpty { oldByID[id] = row }
                oldCount[shape(row), default: 0] += 1
            }
            var kept: [String: Int] = [:]
            var addedRows: [[String: Any]] = []
            for row in newRows {
                let s = shape(row)
                kept[s, default: 0] += 1
                if (kept[s] ?? 0) > (oldCount[s] ?? 0) { addedRows.append(row) }
                // صف قائم زي ما هو: بالـid لو موجود، وبمحتواه لو مش موجود
                if let id = row["id"] as? String, !id.isEmpty,
                   let was = oldByID[id], sameRow(was, row) { continue }
                if (kept[s] ?? 0) <= (oldCount[s] ?? 0) { continue }
                // سطر تصحيح معتمد هو الكتابة الوحيدة المسموحة جوّه الشهر المقفول
                if MonthCorrection.isCorrectionLine(key: key, row: row) { continue }
                guard closedPeriod(row) else { continue }
                return "السطر ده مؤرخ في " + closed.label + " اللي اتقفل، و" + refused
            }
            // **سطر التصحيح في الدفعة**: عكسي، بسبب، وبيحسب العكوس اللي في نفس الكتابة — العكسان على
            // تصحيح واحد في دفعة واحدة كانوا بيعدّوا الاتنين (`MonthCorrection.batchReversalProblem`).
            if let why = MonthCorrection.batchReversalProblem(added: addedRows, old: oldRows, key: key,
                                                              label: closed.label,
                                                              closedPeriod: closedPeriod) {
                return why
            }
            // المحذوف: صف كان مؤرخ في الشهر المقفول واتشال من المستند — **ومفيش استثناء لسطر
            // التصحيح**: الغلط بيترجع بسطر عكسي، مش بمسح. سطر التصحيح ليه استثناء في **الإضافة**
            // بس (فوق)، والحذف ممنوع على الكل (`#u1423j` بند ٢).
            for row in oldRows {
                let s = shape(row)
                guard closedPeriod(row), (kept[s] ?? 0) < (oldCount[s] ?? 0) else { continue }
                return "السطر ده من " + closed.label + " اللي اتقفل واتشال، و" + refused
            }
        }
        return nil
    }

    /// كل المفاتيح اللي قيمتها مصفوفة صفوف في المستند — قبل وبعد. القايمة الثابتة كانت ١١ اسم
    /// و`odue`/`offGone` برّاها، فكانت الكتابة فيهم بتعدّي من غير ما حد يشوفها.
    private static func rowKeys(_ a: [String: Any], _ b: [String: Any]) -> [String] {
        var keys = Set<String>()
        for doc in [a, b] {
            for (key, value) in doc where value is [Any] { keys.insert(key) }
        }
        return keys.sorted()
    }

    /// محتوى السطر بالحرف — مفتاح المطابقة للصفوف اللي بلا `id`.
    private static func shape(_ row: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: row, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    /// الصف زي ما هو؟ (نفس المحتوى بالحرف) — عشان تعديل صف قائم ما يعدّيش من البوابة.
    private static func sameRow(_ a: [String: Any], _ b: [String: Any]) -> Bool {
        guard let x = try? JSONSerialization.data(withJSONObject: a, options: [.sortedKeys]),
              let y = try? JSONSerialization.data(withJSONObject: b, options: [.sortedKeys])
        else { return false }
        return x == y
    }
}
