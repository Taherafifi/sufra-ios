import Foundation

/// حارس الاسترجاع: كل نص بيتلزق في «استرجاع من النص» بيتفحص هنا **قبل** أي كتابة.
///
/// بريف #kd8vo6 على الرأس `9eadb83`. المشكلة اللي بيقفلها: `restore()` كانت بتاخد أي قاموس
/// JSON وتبعته للمستند كنسخة جديدة، فـ`{}` بيدخل والكتيبة بتتمسح بلا فحص ولا نسخة تراجع.
///
/// كل دالة هنا نقية: بتقرا المستند وترجّع قرار أو جملة. مفيش كتابة، ومفيش شبكة، ومفيش `model`.
enum RestoreGuard {

    /// نتيجة فحص النص الملزوق لوحده.
    enum Parsed {
        /// مستند كتيبة مقروء (قبل فحص المخطط والكتيبة والفترة).
        case copy([String: Any])
        /// مرفوض، والجملة بالحرف.
        case refused(String)
    }

    /// نتيجة الفحص الكامل قبل الاستبدال.
    enum Verdict {
        /// مقبول. `warn` موجودة لما النسخة تبقى من غير ختم الكتيبة.
        case accepted([String: Any], warn: String?)
        /// مرفوض، والجملة بالحرف.
        case refused(String)
    }

    /// آخر شهر مقفول في المستند: رقمه والاسم اللي بيتقال في الجملة.
    struct ClosedMonthRef {
        let per: Double
        let label: String
    }

    /// تحذير النسخة اللي من قبل الختم — نصه بالحرف من البريف.
    static let unstampedWarning = "النسخة دي من قبل ما الكتيبة تتختم، فمش مضمون إنها من الكتيبة دي. "
        + "راجع أسماء الضباط في سطر اللي هيتشال قبل ما تأكد."

    /// الحقول الأساسية: المفتاح واسمه العربي في الجملة.
    static let basicFields: [(key: String, name: String)] = [
        ("per", "رقم الشهر"),
        ("officers", "قايمة الضباط"),
        ("meals", "قايمة الوجبات"),
        ("pays", "قايمة التحصيلات"),
        ("sp", "قايمة المصروف"),
    ]

    /// اللي بيتقارن عدده في سطر التأكيد: المفتاح، والاسم، ومفتاح تاني بيتجمع معاه.
    static let countedFields: [(key: String, second: String?, name: String)] = [
        ("pays", nil, "تحصيل"),
        ("meals", nil, "وجبة"),
        ("sp", nil, "مصروف"),
        ("buys", nil, "شراء"),
        ("days", nil, "يوم مقفول"),
        ("settles", nil, "تصفية"),
        // ترتيب المثال في البريف: «14 تحصيل، 3 وجبة، شهر في الأرشيف، 2 ضابط» — الأرشيف قبل الضباط
        ("months", nil, "شهر في الأرشيف"),
        ("officers", nil, "ضابط"),
        ("odebt", "sup", "مورد"),
        ("trash", nil, "صف في السلة"),
    ]

    // MARK: - ١) رفض اللي مش مستند

    /// النص الملزوق: مستند كتيبة، أو جملة رفض. الترتيب زي البريف بالحرف.
    static func document(_ text: String) -> Parsed {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return .refused("مفيش نص في الخانة. الزق النسخة الأول.")
        }
        guard let data = trimmed.data(using: .utf8),
              let any = try? JSONSerialization.jsonObject(with: data) else {
            return .refused("النص ده مش نسخة: مش JSON مقروء. الدفتر زي ما هو، ومفيش حاجة اتغيّرت.")
        }
        guard let object = any as? [String: Any] else {
            return .refused("النسخة لازم تكون مستند كتيبة: قاموس مفاتيح وقيم. "
                            + "اللي اتلزق مش كده، ومفيش حاجة اتغيّرت.")
        }
        if object.isEmpty {
            return .refused("النسخة فاضية — مش فيها ولا مفتاح. القاموس الفاضي ده مش كتيبة، "
                            + "ومفيش حاجة اتغيّرت.")
        }
        for field in basicFields {
            guard let value = object[field.key] else { return .refused(missing(field.name)) }
            if field.key == "per" {
                // رقم الشهر لازم يبقى رقم ≥ ١: «12» نص مقبول زي أي قارئ واحد في التطبيق
                guard let per = figure(value), per >= 1 else { return .refused(missing(field.name)) }
            } else if !(value is [Any]) {
                // المصفوفة الفاضية مقبولة؛ **غياب المفتاح** أو مش مصفوفة هو الرفض
                return .refused(missing(field.name))
            }
        }
        // `tooNew` بترجّع true كمان لو رقم النسخة نص مش رقم — ونفس الرفض
        if DocSchema.tooNew(object) {
            return .refused("النسخة دي مكتوبة بنسخة أحدث من التطبيق اللي معاك، فمش هرجّعها. "
                            + "حدّث التطبيق الأول.")
        }
        return .copy(object)
    }

    private static func missing(_ name: String) -> String {
        "النسخة ناقصة: مفيش فيها «\(name)». مش مستند كتيبة، ومفيش حاجة اتغيّرت."
    }

    // MARK: - ٢) المخطط والكتيبة والفترة

    /// الفحص الكامل. `current` هو المستند اللي في الدفتر دلوقتي.
    static func check(pasted: String, current: [String: Any], battalionID: String) -> Verdict {
        check(pasted: pasted, current: current, battalionID: battalionID,
              lastClosed: lastClosed(current))
    }

    static func check(pasted: String, current: [String: Any], battalionID: String,
                      lastClosed: ClosedMonthRef?) -> Verdict {
        let object: [String: Any]
        switch document(pasted) {
        case let .refused(why): return .refused(why)
        case let .copy(doc): object = doc
        }

        // الختم: نسخة مختمة ⇒ مقارنة قاطعة. نسخة من غير ختم ⇒ تعدي بفحص الأسماء + تحذير.
        var warn: String?
        if let raw = object["bid"] {
            guard let text = raw as? String else {
                return .refused("ختم الكتيبة في النسخة مش مقروء، فمش هعرف إنها من الكتيبة دي. "
                                + "مفيش حاجة اتغيّرت.")
            }
            let stamp = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if stamp.isEmpty {
                warn = unstampedWarning
            } else if stamp.count < 8 {
                return .refused("ختم الكتيبة في النسخة مقطوع أو ناقص، فمش هعتمد عليه. "
                                + "مفيش حاجة اتغيّرت.")
            } else if stamp != battalionID {
                return .refused("النسخة دي من كتيبة تانية — الختم اللي فيها مش ختم الكتيبة دي. "
                                + "مفيش حاجة اتغيّرت.")
            }
        } else {
            warn = unstampedWarning
        }

        if warn != nil {
            let pastedNames = officerNames(object)
            let currentNames = officerNames(current)
            if !pastedNames.isEmpty, !currentNames.isEmpty,
               Set(pastedNames).isDisjoint(with: Set(currentNames)) {
                return .refused("النسخة دي مش من الكتيبة دي: أسماء الضباط فيها ملهاش علاقة باللي "
                                + "في الدفتر (النسخة فيها «\(pastedNames[0])»، والدفتر فيه "
                                + "«\(currentNames[0])»). مفيش حاجة اتغيّرت.")
            }
        }

        // الفترة: نسخة أقدم من آخر شهر مقفول ⇒ رفض، ونسخة من شهر بعد الحالي ⇒ رفض
        if let pastedPer = figure(object["per"]), let closed = lastClosed,
           pastedPer < closed.per {
            return .refused("النسخة دي من قبل قفل شهر \(closed.label). لو رجّعتها، الشهر المقفول "
                            + "هيرجع مفتوح من غير ما حد يطلبه. افتح الشهر من شاشة القفل لو ده اللي "
                            + "عايزه، وبعدها استرجع.")
        }
        if let pastedPer = figure(object["per"]), let currentPer = figure(current["per"]),
           pastedPer > currentPer {
            return .refused("النسخة دي من شهر بعد الشهر اللي في الدفتر (\(Theme.number(currentPer))). "
                            + "الاسترجاع بيرجّع لورا، مش لقدام.")
        }
        return .accepted(object, warn: warn)
    }

    /// آخر شهر مقفول: `closeUndo` والأرشيف، والأكبر فيهم.
    static func lastClosed(_ raw: [String: Any]) -> ClosedMonthRef? {
        var best: ClosedMonthRef?
        if let closed = MonthCloseEngine.closedMonth(raw) {
            best = ClosedMonthRef(per: closed.per, label: closed.label)
        }
        for row in DocRows.read(raw, "months").rows {
            guard let per = figure(row["per"]) else { continue }
            if best == nil || per > best!.per {
                best = ClosedMonthRef(per: per, label: "شهر \(Theme.number(per))")
            }
        }
        return best
    }

    // MARK: - ٤) سطر التأكيد: اللي هيتشال بالاسم والعدد

    /// «الاسترجاع هيشيل من الدفتر: …» — البنود اللي عددها **هيقل** بس.
    static func lossLine(pasted: String, current: [String: Any]) -> String {
        guard case let .copy(object) = document(pasted) else {
            return "الاسترجاع هيستبدل بيانات الشهر الحالية"
        }
        var parts: [String] = []
        for field in countedFields {
            let before = rows(current, field.key) + (field.second.map { rows(current, $0) } ?? 0)
            let after = rows(object, field.key) + (field.second.map { rows(object, $0) } ?? 0)
            let gone = before - after
            guard gone > 0 else { continue }
            // العدد ١ بيتقال من غير رقم: «شهر في الأرشيف» مش «1 شهر في الأرشيف»
            parts.append(gone == 1 ? field.name : "\(Theme.number(Double(gone))) \(field.name)")
        }
        let when = lastEditLine(object)
        if parts.isEmpty {
            return "مفيش فرق في الأعداد بين النسخة والدفتر — الاسترجاع هيستبدل القيم بس." + when
        }
        return "الاسترجاع هيشيل من الدفتر: " + parts.joined(separator: "، ") + "." + when
    }

    /// « النسخة اللي هترجع آخر تعديل فيها يوم 18/12 الساعة 4:10 م.» — أو نص فاضي لو النسخة
    /// مفيهاش أي وقت مقروء: الجملة مابتقولش «وقت مش مسجل»، بتحذف الجزء بس.
    static func lastEditLine(_ doc: [String: Any]) -> String {
        guard let millis = newestInstant(doc) else { return "" }
        return " النسخة اللي هترجع آخر تعديل فيها يوم "
            + stampFormatter.string(from: Date(timeIntervalSince1970: millis / 1000)) + "."
    }

    /// نفس تنسيق `StatementDocument.stamp` بالحرف (dd/MM/yyyy hh:mm a بأرقام لاتينية)، ومكتوب
    /// هنا لأن الحارس بيتبني في البوابة اللي مابتشوفش UIKit.
    private static let stampFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_EG@numbers=latn")
        f.dateFormat = "dd/MM/yyyy hh:mm a"
        return f
    }()

    /// أحدث `at` (بالملي ثانية) في المستند كله، من أي مصفوفة كانت — نفس مشي
    /// `AppModel.newestInstant`، بس نقي وقابل للتست.
    static func newestInstant(_ raw: [String: Any]) -> Double? {
        var newest: Double?
        func walk(_ value: Any) {
            if let dict = value as? [String: Any] {
                if let at = figure(dict["at"]), at > 0 { newest = max(newest ?? 0, at) }
                for (_, inner) in dict { walk(inner) }
            } else if let list = value as? [Any] {
                for inner in list { walk(inner) }
            }
        }
        walk(raw)
        return newest
    }

    // MARK: - قراءة

    /// عدد صفوف مفتاح، أو صفر لو مش موجود/مش مصفوفة.
    private static func rows(_ doc: [String: Any], _ key: String) -> Int {
        (doc[key] as? [Any])?.count ?? 0
    }

    /// أسماء الضباط في مستند، بالترتيب وبلا فراغات.
    static func officerNames(_ doc: [String: Any]) -> [String] {
        DocRows.read(doc, "officers").rows.compactMap { row in
            guard let name = row["name"] as? String else { return nil }
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
    }

    /// رقم من قيمة في المستند: رقم، أو نص بيمر على القارئ الواحد.
    static func figure(_ value: Any?) -> Double? {
        guard let value else { return nil }
        if let n = value as? Int { return Double(n) }
        if let n = value as? Double { return n }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String {
            if case let .number(n) = NumberField.read(s) { return n }
        }
        return nil
    }
}
