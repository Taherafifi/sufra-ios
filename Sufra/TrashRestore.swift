import Foundation

/// الرجوع من السلة — صف واحد، مرة واحدة، في كتابة واحدة.
///
/// السلة هي الآلية، مش مكدس «تراجع»: الصف بيتشال من `trash` ويرجع لجدوله في نفس الكتابة،
/// والثاني على نفس الصف بيترفض بالاسم. الوجبة اللي عليها غاز بترجع بسطرها **وتحميل غازها معاها**
/// (الغاز بيتاخد من نفس الأنبوبة اللي أخده منها وقت الحذف)، ووجبة من شهر مقفول بتترفض قبل أي
/// كتابة — القفل والاعتماد ما بيتلمسوش من باب السلة.
///
/// المرجع: ورقة القرارات `#exkzxk` بند ٢، وبريف التنفيذ `#jk2o6g`.
/// المتوقعات: TRASH-02 · TRASH-03 · TRASH-12 · TRASH-14 · TRASH-19 · TRASH-24 · TRASH-25 ·
/// TRASH-08 · TRASH-13.
enum TrashRestore {

    enum Outcome {
        /// المستند بعد الرجوع، والسطر اللي بيتكتب في السجل.
        case restored(doc: [String: Any], log: String)
        /// مرفوض بجملة تتقال للمستخدم، والمستند ما اتحركش.
        case refused(String)
        /// قايمة فيها سطر مش مقروء: مفيش كتابة، والشاشة بتقول جملتها المعتادة.
        case unreadable
    }

    /// مفتاح الصف في السلة: المعرّف، وإلا نوعه واللحظة اللي اتحذف فيها.
    /// الصفوف القديمة اللي اتكتبت قبل ما كل سطر ياخد معرّف لسه بتنفتح بالمفتاح ده.
    static func key(_ row: [String: Any]) -> String {
        if let id = row["id"] as? String, !id.isEmpty { return id }
        let at = Int((((row["at"] as? Double) ?? 0)).rounded())
        return "t" + String(at) + ":" + ((row["kind"] as? String) ?? "")
    }

    /// القرار كله في مكان واحد: الصف موجود؟ نوعه إيه؟ والمستند بعد الرجوع إيه؟
    static func restore(_ raw: [String: Any], key: String) -> Outcome {
        let trash = DocRows.read(raw, "trash")
        if trash.rejected > 0 { return .unreadable }
        guard let entry = trash.rows.first(where: { TrashRestore.key($0) == key }) else {
            return .refused("الصف ده مش في السلة — يمكن اترجّع أو اتمسح خلاص.")
        }
        let payload = (entry["row"] as? [String: Any]) ?? [:]
        let kind = (entry["kind"] as? String) ?? ""
        switch kind {
        case "meal":
            return meal(raw, payload: payload, trashKey: key)
        case PurchaseTrash.kind:
            return purchase(raw, payload: payload, trashKey: key)
        case "spend":
            return spend(raw, payload: payload, trashKey: key)
        case "officer":
            return officer(raw, payload: payload, trashKey: key)
        case "issue":
            return issue(raw, payload: payload, trashKey: key)
        default:
            // النوع الغريب بيترفض **قبل** أي مسح: الصف فضل مكانه، ومفيش سطر «استرجاع» بيتكتب
            // على حاجة ما رجعتش (المخالفة #xspykq: صف الديمو نوعه sp والحقيقي spend).
            return .refused("صف السلة نوعه «" + kind + "» مش معروف للتطبيق، فمش هقدر أرجّعه. "
                + "الصف فضل مكانه زي ما هو.")
        }
    }

    /// السلة فاضية: مفيش كتابة ومفيش سطر في السجل. الحذف النهائي كان بيكتب «تفريغ السلة» على سلة
    /// فاضية أصلاً، فالدفتر كان بياخد نسخة جديدة وسطر لوج على حاجة ما حصلتش. المتوقع اللي وصل
    /// منقولًا عبر الوكيل الرئيسي: لا كراش ولا سجل وهمي — ومصدره **مش ممسوك** في إيد المنفّذ.
    /// الدليل على السلوك نفسه تستات `SufraTests/TrashNoopTests.swift`.
    static func isEmpty(_ raw: [String: Any]) -> Bool {
        let trash = DocRows.read(raw, "trash")
        return trash.rejected == 0 && trash.rows.isEmpty
    }

    /// الصف مش في السلة: رفض بالاسم قبل أي كتابة — نفس قاعدة الاسترجاع، بس للحذف النهائي.
    /// `nil` لما القايمة نفسها مش مقروءة: الشاشة عندها جملتها في الحالة دي.
    static func purgeProblem(_ raw: [String: Any], key: String) -> String? {
        let trash = DocRows.read(raw, "trash")
        if trash.rejected > 0 { return nil }
        guard trash.rows.contains(where: { TrashRestore.key($0) == key }) else {
            return "الصف ده مش في السلة خلاص — يمكن اترجّع أو اتمسح."
        }
        return nil
    }

    // MARK: - الوجبة

    private static func meal(_ raw: [String: Any], payload: [String: Any], trashKey: String) -> Outcome {
        let id = (payload["id"] as? String) ?? ""
        guard !payload.isEmpty, !id.isEmpty else {
            return .refused("صف الوجبة اللي في السلة مالوش نسخة محفوظة، فمش هينفع يرجّع.")
        }
        guard let meals = DocRows.writable(raw["meals"]) else { return .unreadable }
        // الثاني على نفس الصف: لا وجبة مكررة ولا سحب مزدوج للغاز (TRASH-25)
        if meals.contains(where: { (($0["id"] as? String) ?? "") == id }) {
            return .refused("الوجبة دي في الجدول خلاص — مفيش سطر تاني بنفس الوجبة.")
        }
        if let why = closedPeriod(raw, payload: payload) { return .refused(why) }

        let cents = (payload["gasCents"] as? Double) ?? 0
        let cylinder = (payload["gasCylinder"] as? String) ?? ""
        guard var doc = MealEdit.applied(raw, row: payload, cylinderID: cylinder, gasDelta: Int(cents)) else {
            return .unreadable
        }
        guard var rows = DocRows.writable(doc["trash"]) else { return .unreadable }
        rows.removeAll { TrashRestore.key($0) == trashKey }
        doc["trash"] = rows

        var log = "استرجاع وجبة " + ((payload["name"] as? String) ?? "") + " من السلة"
        if cents > 0.5 && !cylinder.isEmpty {
            log += ": رجّع " + NumberText.plain(cents / 100) + " جنيه غاز على الأنبوبة "
                + String(cylinder.suffix(4))
        }
        return .restored(doc: doc, log: log)
    }

    /// الوجبة اللي فترتها اتقفلت مابتترجعش من هنا: الباب ده ما بيكسرش قفل شهر ولا اعتمادًا
    /// (TRASH-03 · TRASH-19). الرفض قبل أي كتابة، وباسم الشهر.
    private static func closedPeriod(_ raw: [String: Any], payload: [String: Any]) -> String? {
        guard MonthCloseEngine.isLocked(raw) else { return nil }
        let per = (payload["p"] as? Double) ?? 0
        let open = (raw["per"] as? Double) ?? 0
        // صف بلا فترة (اتكتب قبل ما الفترة تتسجّل) مش من شهر مقفول: مالوش فترة نقول عليها مقفولة
        guard per > 0, abs(per - open) > 0.001 else { return nil }
        let month = MonthCloseEngine.closedMonth(raw)?.label ?? "شهر مقفول"
        return "وجبة من شهر مقفول (" + month + ") — افتح الشهر الأول. القفل والاعتماد ما بيتغيّروش من باب السلة."
    }

    // MARK: - المصروف

    private static func spend(_ raw: [String: Any], payload: [String: Any], trashKey: String) -> Outcome {
        let id = (payload["id"] as? String) ?? ""
        guard !payload.isEmpty, !id.isEmpty else {
            return .refused("صف المصروف اللي في السلة مالوش نسخة محفوظة، فمش هينفع يرجّع.")
        }
        guard var spends = DocRows.writable(raw["sp"]) else { return .unreadable }
        if spends.contains(where: { (($0["id"] as? String) ?? "") == id }) {
            return .refused("المصروف ده في القايمة خلاص — مفيش سطر تاني بنفس المصروف.")
        }
        spends.append(payload)
        var doc = raw
        doc["sp"] = spends
        guard var rows = DocRows.writable(doc["trash"]) else { return .unreadable }
        rows.removeAll { TrashRestore.key($0) == trashKey }
        doc["trash"] = rows
        let who = (payload["who"] as? String) ?? ""
        return .restored(doc: doc, log: "استرجاع مصروف " + (who.isEmpty ? "من السلة" : who))
    }

    // MARK: - الضابط

    private static func officer(_ raw: [String: Any], payload: [String: Any], trashKey: String) -> Outcome {
        let id = (payload["id"] as? String) ?? ""
        guard !payload.isEmpty, !id.isEmpty else {
            return .refused("صف الضابط اللي في السلة مالوش نسخة محفوظة، فمش هينفع يرجّع.")
        }
        guard var officers = DocRows.writable(raw["officers"]) else { return .unreadable }
        if officers.contains(where: { (($0["id"] as? String) ?? "") == id }) {
            return .refused("الضابط ده في الكشف خلاص — مفيش سطر تاني بنفس الاسم.")
        }
        officers.append(payload)
        var doc = raw
        doc["officers"] = officers
        guard var rows = DocRows.writable(doc["trash"]) else { return .unreadable }
        rows.removeAll { TrashRestore.key($0) == trashKey }
        doc["trash"] = rows
        let name = (payload["name"] as? String) ?? ""
        return .restored(doc: doc, log: "استرجاع ضابط " + (name.isEmpty ? "من السلة" : name))
    }

    // MARK: - صرف المراقبة

    /// صرف اتشال من شاشة المراقبة بيرجع بنفس السطره. الحذف هناك كان نهائي بصمت والسلة ما
    /// بتشوفهوش (بند ٧٣ب)، والسلة بقت بتحمله زي أي نوع تاني (بند ٩).
    private static func issue(_ raw: [String: Any], payload: [String: Any], trashKey: String) -> Outcome {
        let id = (payload["id"] as? String) ?? ""
        guard !payload.isEmpty, !id.isEmpty else {
            return .refused("صف الصرف اللي في السلة مالوش نسخة محفوظة، فمش هينفع يرجّع.")
        }
        guard var issues = DocRows.writable(raw["iss"]) else { return .unreadable }
        if issues.contains(where: { (($0["id"] as? String) ?? "") == id }) {
            return .refused("الصرف ده في القايمة خلاص — مفيش سطر تاني بنفس الصرف.")
        }
        issues.append(payload)
        var doc = raw
        doc["iss"] = issues
        guard var rows = DocRows.writable(doc["trash"]) else { return .unreadable }
        rows.removeAll { TrashRestore.key($0) == trashKey }
        doc["trash"] = rows
        let item = (payload["item"] as? String) ?? ""
        return .restored(doc: doc, log: "استرجاع صرف " + (item.isEmpty ? "من السلة" : item))
    }

    // MARK: - المشتريات

    private static func purchase(_ raw: [String: Any], payload: [String: Any], trashKey: String) -> Outcome {
        guard let buys = DocRows.writable(raw["buys"]) else { return .unreadable }
        guard let back = PurchaseTrash.returned(payload, into: buys) else {
            return .refused(PurchaseTrash.refusal(payload)
                ?? "صف المشتريات ده مش هينفع يرجّع من السلة.")
        }
        var doc = raw
        doc["buys"] = back
        guard var rows = DocRows.writable(doc["trash"]) else { return .unreadable }
        rows.removeAll { TrashRestore.key($0) == trashKey }
        doc["trash"] = rows
        return .restored(doc: doc, log: "استرجاع مشتريات " + PurchaseTrash.label(payload) + " من السلة")
    }
}
