import Foundation

/// ملف بيانات العضو المفصول: حسابه، ودفعاته، وعهدته، ونقصه، وتسويته — من غير أي بيانات كتيبة.
///
/// المشكلة اللي الملف ده موجود عشانها: **مستند الكتيبة مش مفتوح بالهوية**. الضباط في المستند
/// مكتوبين بالاسم (`officers`, `pays.officer`, `custodies.who`, `handovers.from`)، مش بـ`user_id`.
/// فالسؤال اللي قبل أي سطر: الاسم ده لواحد؟
///
/// لو الاسم فريد، السطر بيتنسب له. لو مكرر، السطر بيروح قسم «مش مؤكد إنها ليك» ومعاه سببه — مش
/// بيتنسب ومش بيتشال. السبب إن التصدير الغلط مش بيرجع: البيانات خرجت ومش هتعرف تلمّها.
///
/// واللي مربوطة بـ`user_id` (`payment_requests`, `messages`, `member_settlements`) مالهاش المشكلة
/// دي أصلًا، وبتتنسب بالهوية على طول.
enum MemberExport {

    // MARK: النسبة

    /// الاسم اللي في المستند بيفضل نص حر: مسافات زيادة، حروف مختلفة، والاسم نفسه ممكن يتكتب مرتين.
    static func normalise(_ name: String) -> String {
        name.split(whereSeparator: { $0 == " " || $0 == "\u{00A0}" || $0 == "\t" || $0 == "\n" })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    enum Attribution: Equatable {
        case his
        case unconfirmed(String)
    }

    static let duplicateNameReason = "فيه ضابط تاني بنفس الاسم في نفس الكتيبة، فالسطر ده ممكن يكون ليه"
    static let unknownNameReason = "الاسم مش متسجل في مستند الكتيبة، فمش ممكن ننسب السطر ليك"
    static let emptyNameReason = "مفيش اسم مسجل على السطر، فمش ممكن ننسبه لحد"

    /// هل السطر بتاعه؟ الضباط هنا لازم يكونوا **كل** الأسماء في المستند: اللي على الجدول واللي
    /// مشيوا، لأن السطر ممكن يكون اتكتب قبل ما حد يمشي.
    static func attribution(name: String, amongOfficers names: [String]) -> Attribution {
        let mine = normalise(name)
        if mine.isEmpty { return .unconfirmed(emptyNameReason) }
        let matches = names.filter { normalise($0) == mine }
        if matches.count > 1 { return .unconfirmed(duplicateNameReason) }
        if matches.isEmpty { return .unconfirmed(unknownNameReason) }
        return .his
    }

    // MARK: المدخلات

    struct Account: Equatable {
        let name: String
        let role: String
        let battalionName: String
        let joinedAt: String?
        let dischargedAt: String?
    }

    /// سطر في كشف حسابه. `officer` هو الاسم اللي مكتوب في المستند — ومنه بتيجي النسبة.
    struct RawLine: Equatable {
        let date: String
        let kind: String
        let amount: Double?
        let note: String
        let officer: String
    }

    struct Line: Equatable {
        let date: String
        let kind: String
        let amount: Double?
        let note: String
        /// السبب موجود في قسم «مش مؤكد» بس، وفاضي في المؤكد.
        let reason: String?
    }

    struct Meals: Equatable {
        let count: Int
        let share: Double
    }

    struct Package: Equatable {
        let account: Account
        /// كشف حسابه: المؤكد بس.
        let statement: [Line]
        /// اللي مش ممكن ننسبه له، وسببه على كل سطر.
        let unconfirmed: [Line]
        let meals: Meals
        let excluded: String
    }

    // MARK: اللي مش في الملف

    static let excludedNote =
        "اللي مش في الملف: بيانات الكتيبة — المخزون، المشتريات، الموردين، الخزنة، إجماليات الكتيبة، "
        + "وباقي الأعضاء. دي مش بياناتك. لو محتاجها، اطلبها من مسؤول الكتيبة."

    // MARK: التجميع

    /// بيقسّم سطور المستند لمؤكد ومش مؤكد. السطور اللي جاية بالهوية (طلبات السداد، الرسايل،
    /// التسوية) ما بتمرّش من هنا أصلًا، وبتتحط في الكشف على طول.
    static func split(_ lines: [RawLine], amongOfficers names: [String])
        -> (statement: [Line], unconfirmed: [Line]) {
        var confirmed: [Line] = []
        var unsure: [Line] = []
        for line in lines {
            switch attribution(name: line.officer, amongOfficers: names) {
            case .his:
                confirmed.append(Line(date: line.date, kind: line.kind, amount: line.amount,
                                      note: line.note, reason: nil))
            case .unconfirmed(let why):
                unsure.append(Line(date: line.date, kind: line.kind, amount: line.amount,
                                   note: line.note, reason: why))
            }
        }
        return (confirmed, unsure)
    }

    // MARK: سجل العمليات

    /// سطر في سجل الكتيبة: مين عمل إيه وامتى. النص اللي جاي من السيرفر **مش بيتطبع**، لأنه بيحمل
    /// مبالغ وأسماء وحالة الكتيبة. اللي بيتطبع وسم من جدول عندنا، فمهما كان في السطر، الملف ما
    /// بيخرجش منه حاجة.
    struct LogEntry: Equatable {
        let at: String
        let action: String
        let officer: String
    }

    static let battalionOnlyReason = "السطر ده بيخص الكتيبة مش حسابك"

    /// الأوسمة المسموحة. المفتاح كلمة في نص العملية، والوسم جملة ثابتة مكتوبة هنا.
    static let logLabels: [(key: String, label: String)] = [
        ("وجب", "سجّلت أو عدّلت وجبة"),
        ("مشتر", "سجّلت مشترى"),
        ("صرف", "سجّلت صرف"),
        ("عهد", "حرّكت عهدة"),
        ("خزن", "حرّكت الخزنة"),
        ("دفع", "سجّلت دفعة"),
        ("مسح", "مسحت سطر"),
        ("حذف", "مسحت سطر"),
        ("تعديل", "عدّلت سطر"),
        ("تسليم", "عملت تسليم")
    ]

    /// وسم آمن، أو nil لو العملية مش معروفة. nil معناها السطر ما يتطبعش: التنقيح بالنص مش مضمون،
    /// واللي مش مضمون ما بيتحطش في ملف بيطلع من عندنا.
    static func logLabel(_ action: String) -> String? {
        for row in logLabels where action.contains(row.key) { return row.label }
        return nil
    }

    /// سطور السجل: بتنسب له الأول (زي أي سطر في المستند)، وبعدها بتتحول لوسم. اللي مالوش وسم بيروح
    /// «مش مؤكد» بسببه، مش بيتشال ومش بيتطبع زي ما هو.
    static func logLines(_ entries: [LogEntry], amongOfficers names: [String])
        -> (statement: [Line], unconfirmed: [Line]) {
        var confirmed: [Line] = []
        var unsure: [Line] = []
        for entry in entries {
            switch attribution(name: entry.officer, amongOfficers: names) {
            case .unconfirmed(let why):
                unsure.append(Line(date: entry.at, kind: "", amount: nil, note: "", reason: why))
            case .his:
                if let label = logLabel(entry.action) {
                    confirmed.append(Line(date: entry.at, kind: label, amount: nil, note: "",
                                          reason: nil))
                } else {
                    unsure.append(Line(date: entry.at, kind: "", amount: nil, note: "",
                                       reason: battalionOnlyReason))
                }
            }
        }
        return (confirmed, unsure)
    }

    // MARK: الملخص المقروء

    static func summary(_ package: Package) -> String {
        var out: [String] = []
        out.append("بيانات حسابك في سفرة")
        out.append("")
        out.append("الاسم: " + package.account.name)
        out.append("الدور: " + package.account.role)
        if !package.account.battalionName.isEmpty {
            out.append("الكتيبة: " + package.account.battalionName)
        }
        if let joined = package.account.joinedAt, !joined.isEmpty {
            out.append("تاريخ الانضمام: " + joined)
        }
        if let left = package.account.dischargedAt, !left.isEmpty {
            out.append("تاريخ الفصل: " + left)
        }
        out.append("")

        out.append("كشف حسابك (\(package.statement.count))")
        if package.statement.isEmpty {
            out.append("مفيش حركات مسجلة عليك.")
        } else {
            for line in package.statement {
                out.append("- " + describe(line))
            }
        }
        out.append("")

        out.append("الوجبات: " + String(package.meals.count) + " وجبة، ونصيبك "
                   + Theme.number(package.meals.share))
        out.append("")

        if !package.unconfirmed.isEmpty {
            out.append("سطور مش مؤكد إنها ليك (\(package.unconfirmed.count))")
            out.append("دي سطور مكتوب عليها اسمك، بس مش ممكن نتأكد إنها بتاعتك. سيبناها هنا بدل ما نحسبها "
                       + "عليك أو نشيلها.")
            for line in package.unconfirmed {
                let why = line.reason ?? ""
                out.append("- " + describe(line) + " — " + why)
            }
            out.append("")
        }

        out.append(excludedNote)
        return out.joined(separator: "\n")
    }

    private static func describe(_ line: Line) -> String {
        var parts = [line.date, line.kind]
        if let amount = line.amount { parts.append(Theme.number(amount)) }
        if !line.note.isEmpty { parts.append(line.note) }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    // MARK: الملف نفسه

    /// JSON بمفاتيح ثابتة الترتيب، عشان نفس البيانات تطلع نفس الملف في كل مرة.
    static func json(_ package: Package) -> String {
        func line(_ l: Line) -> [String: Any] {
            var row: [String: Any] = ["date": l.date, "kind": l.kind, "note": l.note]
            if let amount = l.amount { row["amount"] = amount }
            if let reason = l.reason { row["reason"] = reason }
            return row
        }
        var account: [String: Any] = [
            "name": package.account.name,
            "role": package.account.role,
            "battalion": package.account.battalionName
        ]
        if let joined = package.account.joinedAt { account["joined_at"] = joined }
        if let left = package.account.dischargedAt { account["discharged_at"] = left }

        let root: [String: Any] = [
            "account": account,
            "account_statement": package.statement.map(line),
            "unconfirmed": package.unconfirmed.map(line),
            "meals": ["count": package.meals.count, "share": package.meals.share],
            "excluded": package.excluded
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: root,
                                                     options: [.prettyPrinted, .sortedKeys,
                                                               .withoutEscapingSlashes]),
              let text = String(data: data, encoding: .utf8)
        else { return "{}" }
        return text
    }
}
