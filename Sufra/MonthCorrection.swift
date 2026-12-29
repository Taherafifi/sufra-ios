import Foundation

/// سطر «تصحيح شهر مقفول»: الغلطة اللي بعد القفل بتتصلّح **فلوس بس** في الشهر الجديد، بوسمه واسم
/// الشهر اللي بيتصحح والسبب ومين عليه — والرقم بيتحرك فعليًا في `AccountRow.standing`.
///
/// - **مصفوفة الرقم (معتمدة من الناظر 8:02ص):** `officerDues` (المفتاح الخام `odue`) — بيجمعها
///   `BalanceEngine.officerDue` وتدخل `opening` في `BalanceEngine.accounts`، و`opening` بيدخل
///   `total` ثم `balance` ثم `standing`. مش `pays` (دي كاش وصل الخزنة) ومش `open` (ده مرحّل القفل).
/// - **المتصفّى:** نصيبه دين باسمه في «مشيوا وعليهم رصيد» — صف `offGone` — بلا توزيع على حد.
/// - **الغلط بسطر عكسي** مش مسح: نفس السطر بمبلغ بالسالب، والسطران يفضلوا ظاهرين.
///
/// المرجع: ورقة `#exkzxk` بند ٣ (المعتمد `#rrftal`)، وبريف `#qyxkow`، ومتوقعات
/// MON-23 · MON-24 · MON-25 · MON-26 · MON-27.
enum MonthCorrection {

    /// الحقل المستقل اللي بيوسم سطر التصحيح — `corr: true`. مش السبب (`why`) ومش النوع (`how`):
    /// السبب بيتكتب في أي سطر، والنوع في `offGone` لازم يفضل `debt` عشان `BalanceEngine.departedOwed`
    /// يعدّه. الوسم حقل لوحده عشان «سطر فيه سبب» ما يبقاش «سطر تصحيح» (`#u1423j` بند ١).
    static let markKey = "corr"

    /// السطر ده تصحيح معتمد في المصفوفة دي؟ — البوابة (`MonthCloseGate`) بتقراه: السطر الموسوم
    /// بـ`corr: true` هو الطريقة المعتمدة الوحيدة للكتابة جوّه شهر مقفول، وغيره بيترفض.
    static func isCorrectionLine(key: String, row: [String: Any]) -> Bool {
        switch key {
        case "odue", "offGone":
            return (row[markKey] as? Bool) == true
        default:
            return false
        }
    }

    enum Outcome {
        case written(doc: [String: Any], log: String)
        case refused(String)
    }

    struct Draft {
        /// الفترة اللي بيتصحح فيها (الشهر المقفول). لازم تكون قبل الفترة المفتوحة.
        var month: Double = 0
        /// المبلغ: موجب = عليه، سالب = له.
        var amount: Double = 0
        var reason: String = ""
        /// ضابط لسه على الكشف.
        var officerID: String = ""
        /// أو واحد مشي (المتصفّى).
        var departedName: String = ""
        /// أي محاولة تصحح كمية بترفض بالاسم — التصحيح فلوس بس.
        var quantity: String = ""
        /// سطر عكسي: بيرجّع تصحيح قبله بمبلغ بالسالب. السالب مسموح في السطر ده **بس**
        /// (قرار، مصدره مش ممسوك — مسجّل في supabase/notes/2026-12-29_door2-decisions.md).
        var reversal: Bool = false
    }

    /// السطر بعد ما يتكتب، أو الرفض بجملة بالاسم. المستند ما بيتغيّرش في أي رفض.
    static func written(_ raw: [String: Any], draft: Draft, isManager: Bool) -> Outcome {
        guard isManager else { return .refused(Authority.notManager) }
        let reason = draft.reason.trimmingCharacters(in: .whitespacesAndNewlines)
        if !draft.quantity.trimmingCharacters(in: .whitespaces).isEmpty {
            return .refused("التصحيح ده فلوس بس مش كميات: الكمية (\(draft.quantity)) مابتتصححش من هنا. "
                + "المخزون وأرقامه ما بيتغيّروش بسطر تصحيح.")
        }
        if reason.isEmpty {
            return .refused("سطر التصحيح لازم يقول السبب — من غير سبب مفيش تصحيح.")
        }
        if abs(draft.amount) < 0.005 {
            return .refused("سطر التصحيح بمبلغ صفر مابيغيّرش حاجة. اكتب المبلغ.")
        }
        // السالب مالوش معنى إلا في سطر عكسي بيرجّع تصحيح قبله (قرار، مصدره مش ممسوك — مسجّل في supabase/notes/2026-12-29_door2-decisions.md)
        if draft.amount < 0, !draft.reversal {
            return .refused("المبلغ بالسالب بيتكتب في سطر عكسي بس. علّم «سطر عكسي» الأول، "
                + "أو اكتب المبلغ موجب.")
        }
        if draft.reversal, draft.amount > 0 {
            return .refused("السطر العكسي بيرجّع تصحيح قبله، فمبلغه بالسالب. اكتب المبلغ بالسالب.")
        }
        let open = (raw["per"] as? Double) ?? 0
        guard draft.month > 0, abs(draft.month - open) > 0.001 else {
            return .refused("التصحيح بيتكتب على شهر مقفول. الشهر المفتوح بيتصلّح بسطوره العادية.")
        }
        guard MonthCloseEngine.isLocked(raw),
              let closed = MonthCloseEngine.closedMonth(raw),
              abs(draft.month - closed.per) < 0.001
        else {
            return .refused("الشهر ده مش شهر مقفول محفوظ عندنا، فمفيش حاجة تتصحح فيه من هنا.")
        }
        let month = closed.label
        // **الشهر المقفول بيتصلح بسطر عكسي** (قرار طاهر، ٢٩ ديسمبر ٢٠٢٦): التصحيح الموجب كان بيضيف صف
        // جديد في شهر مقفول، ووسم `corr` كان بيدخل أي صف — يعني أي عميل يقدر يكتب أي حاجة. الموجب
        // بيترفض بالاسم، والجملة بتقول العكسي هيعمل إيه بدل ما تسيب اللي بيكتب يخمّن.
        if draft.amount > 0 {
            let onDeparted = draft.officerID.isEmpty
            let rows = DocRows.read(raw, onDeparted ? "offGone" : "odue").rows
            let person = onDeparted ? draft.departedName : officerName(raw, draft.officerID)
            let who: ([String: Any]) -> Bool = onDeparted
                ? { (($0["who"] as? String) ?? "") == draft.departedName }
                : { ($0["o"] as? String) == draft.officerID }
            return .refused(reversalOnlyNote(rows, amount: draft.amount, month: draft.month,
                                             person: person, label: month, who: who))
        }
        if !draft.officerID.isEmpty {
            guard DocRows.writable(raw["officers"]) != nil else { return .refused(unreadable) }
            guard DocRows.writable(raw["odue"]) != nil || raw["odue"] == nil else { return .refused(unreadable) }
            var doc = raw
            var dues = DocRows.read(raw, "odue").rows
            if draft.reversal,
               let why = reversalProblem(dues, amount: draft.amount, month: draft.month,
                                         who: { ($0["o"] as? String) == draft.officerID }) {
                return .refused(why)
            }
            dues.append(["o": draft.officerID, "a": draft.amount,
                         "why": reason, "per": draft.month, markKey: true])
            doc["odue"] = dues
            let name = officerName(raw, draft.officerID)
            return .written(doc: doc, log: "تصحيح شهر مقفول: " + month + " — " + reason
                + " — على " + name + " — " + money(draft.amount) + " جنيه")
        }
        if !draft.departedName.trimmingCharacters(in: .whitespaces).isEmpty {
            guard DocRows.writable(raw["offGone"]) != nil || raw["offGone"] == nil else {
                return .refused(unreadable)
            }
            var doc = raw
            var gone = DocRows.read(raw, "offGone").rows
            if draft.reversal,
               let why = reversalProblem(gone, amount: draft.amount, month: draft.month,
                                         who: { (($0["who"] as? String) ?? "") == draft.departedName }) {
                return .refused(why)
            }
            // دين باسمه، بلا توزيع: صف واحد على اسمه هو، ومحدش بياخد نصيبه.
            // `how` لازم تبقى `debt`: `BalanceEngine.departedOwed` بيعدّ النوع ده بس، فسطر تصحيح
            // مكتوب بوسم تاني كان بيتكتب ومابيدخلش الرصيد أبدًا (عيب ١ في `#mhil55`).
            // و`dep` حقل **رقم** في `GoneOfficer`، والاسم مكانه `who` اللي الشاشة بتقرا منه —
            // الاسم كان بيتكتب في `dep` فيضيع والحقل الرقمي يبقى نص (عيب ٢ في `#mhil55`).
            gone.append(["dep": 0, "who": draft.departedName, "how": "debt", "why": reason,
                         markKey: true,
                         "a": draft.amount, "per": draft.month])
            doc["offGone"] = gone
            return .written(doc: doc, log: "تصحيح شهر مقفول: " + month + " — " + reason
                + " — على " + draft.departedName + " (مشي) — " + money(draft.amount) + " جنيه")
        }
        return .refused("سطر التصحيح لازم يقول على مين: ضابط على الكشف أو واحد مشي.")
    }

    /// السطر العكسي بيرجّع تصحيح قبله: لازم يكون فيه سطر تصحيح على نفس الشخص ونفس الشهر بنفس
    /// المبلغ، ولسه ما اترجّعش. من غير الشرط ده، عكسي بـ−١٠٠٠ على تصحيح +١٠٠ كان بيعدّي ويسيب
    /// الرصيد −٩٠٠ — يعني السطر العكسي بخصم من غير ما يرجّع حاجة (ملاحظة المراجعة ١).
    private static func reversalProblem(_ rows: [[String: Any]], amount: Double, month: Double,
                                        who: ([String: Any]) -> Bool) -> String? {
        let magnitude = abs(amount)
        let corrections = rows.filter { row in
            (row[markKey] as? Bool) == true
                && abs(number(row["per"]) - month) < 0.001
                && who(row)
        }
        guard corrections.contains(where: { abs(number($0["a"]) - magnitude) < 0.005 }) else {
            return "مفيش تصحيح بالمبلغ ده على الشخص ده في الشهر ده، فمفيش حاجة تترجّع. "
                + "السطر العكسي بيرجّع تصحيح قبله بنفس المبلغ."
        }
        let net = corrections.reduce(0.0) { $0 + number($1["a"]) }
        guard net >= magnitude - 0.005 else {
            return "التصحيح ده اترجّع خلاص — السطر العكسي مابيرجّعش نفس التصحيح مرتين."
        }
        return nil
    }

    /// **العكوس اللي في كتابة واحدة**: بيرجّع جملة الرفض أو `nil`.
    /// الحارس على السيرفر بيقارن بالمخزّن، فسطرين عكسيين على نفس التصحيح في دفعة واحدة كانوا
    /// بيعدّوا الاتنين ويسيبوا المجموع سالب. هنا بنحسب الدفعة كلها قبل ما تتبعت.
    static func batchReversalProblem(added: [[String: Any]], old: [[String: Any]], key: String,
                                     label: String,
                                     closedPeriod: ([String: Any]) -> Bool) -> String? {
        guard key == "odue" || key == "offGone" else { return nil }
        let personKey = key == "odue" ? "o" : "who"
        let corrections = added.filter { isCorrectionLine(key: key, row: $0) }
        guard !corrections.isEmpty else { return nil }
        for person in Set(corrections.map { ($0[personKey] as? String) ?? "" }) {
            var net = old.filter {
                isCorrectionLine(key: key, row: $0)
                    && (($0[personKey] as? String) ?? "") == person
                    && closedPeriod($0)
            }.reduce(0.0) { $0 + number($1["a"]) }
            for row in corrections where ((row[personKey] as? String) ?? "") == person {
                let amount = number(row["a"])
                let magnitude = abs(amount)
                let why = ((row["why"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if why.isEmpty {
                    return "سطر التصحيح في " + label + " لازم يقول السبب — من غير سبب مفيش تصحيح."
                }
                if amount >= 0 {
                    return "الشهر المقفول بيتصلح بسطر عكسي، مش بتصحيح موجب. السطر ده ما اتحفظش."
                }
                guard net >= magnitude - 0.005 else {
                    return "في الكتابة دي أكتر من سطر عكسي على نفس التصحيح في " + label
                        + "، أو عكسي على تصحيح مش موجود. السطر ده ما اتحفظش."
                }
                net -= magnitude
            }
        }
        return nil
    }

    /// جملة الشهر المقفول: بيتصلح بالعكسي بس، وإيه اللي العكسي هيعمله بالمبلغ اللي اتكتب.
    /// نفس الجملة بتظهر في الشاشة قبل الحفظ وبتتنطق في الرفض من المحرّك — مصدر واحد للاتنين.
    static func reversalOnlyNote(_ rows: [[String: Any]], amount: Double, month: Double,
                                 person: String, label: String,
                                 who: ([String: Any]) -> Bool) -> String {
        let trimmed = person.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "الشخص ده" : trimmed
        let opening = "الشهر المقفول بيتصلح بسطر عكسي، مش بتصحيح موجب. "
        let corrections = rows.filter { row in
            (row[markKey] as? Bool) == true
                && abs(number(row["per"]) - month) < 0.001
                && who(row)
        }
        let magnitude = abs(amount)
        if corrections.contains(where: { abs(number($0["a"]) - magnitude) < 0.005 }) {
            let net = corrections.reduce(0.0) { $0 + number($1["a"]) }
            if net >= magnitude - 0.005 {
                return opening + "العكسي بـ" + money(magnitude) + " هيرجّع التصحيح اللي على " + name
                    + " في " + label + "، والرصيد يرجع زي ما كان قبل التصحيح. علّم «سطر عكسي» "
                    + "واكتب " + money(magnitude) + "."
            }
            return opening + "التصحيح اللي على " + name + " في " + label
                + " اترجّع خلاص — مفيش حاجة تترجّع تاني بالسطر العكسي."
        }
        if corrections.isEmpty {
            return opening + "ومفيش أي تصحيح على " + name + " في " + label + " يترجّع. العكسي بيرجّع "
                + "تصحيح موجود، مش بيكتب تصحيح جديد."
        }
        let existing = money(abs(corrections.reduce(0.0) { $0 + number($1["a"]) }))
        return opening + "التصحيح الموجود على " + name + " في " + label + " بـ" + existing
            + " جنيه، فالعكسي لازم بنفس المبلغ ده."
    }

    /// رقم من مستند JSON، أو صفر. الصفوف بتتكتب بـ`Double` وبتتقرا من نسخ قديمة بـ`Int`.
    private static func number(_ any: Any?) -> Double {
        if let d = any as? Double { return d }
        if let n = any as? Int { return Double(n) }
        return 0
    }

    private static let unreadable = "القايمة اللي التصحيح هيكتب فيها فيها سطر مش مقروء، فمفيش كتابة."

    private static func officerName(_ raw: [String: Any], _ id: String) -> String {
        for row in DocRows.read(raw, "officers").rows where ((row["id"] as? String) ?? "") == id {
            let name = (row["name"] as? String) ?? ""
            if !name.isEmpty { return name }
        }
        return "ضابط " + id
    }

    private static func money(_ x: Double) -> String { NumberText.plain(abs(x)) }
}
