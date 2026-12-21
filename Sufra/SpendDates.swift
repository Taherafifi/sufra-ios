import Foundation

/// تاريخ المصروف وفترته: the day the money left and the month the drawer counts it in.
///
/// The row carries the current period (`doc.per`) and whatever day the picker held. A day picked
/// before the current month began therefore wrote a row whose two dates disagree: the drawer took
/// the money out of a month the day does not belong to, and that month is closed — money cannot
/// move in a closed month. The day is refused instead, and the row can never carry two months.
///
/// Kept out of `SpendEngine` so it is testable without the balance engine.
enum SpendDates {

    /// اليوم نفسه: `2026-13-40` أو `2026-02-30` مش أيام، ومكانها هنا — في البوابة اللي كل
    /// المسارات بتعدّي عليها — مش في مسار مسار. النص منقول من `MealWriter.dayProblem` بالحرف
    /// عشان الوجبات والمصروفات يقولوا نفس الكلام.
    static func dayProblem(_ text: String) -> String? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return nil }
        let parts = t.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]),
              y > 1900, (1...12).contains(m), (1...31).contains(d) else {
            return "«" + t + "» مش تاريخ. اكتبه زي 2026-12-18."
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd"
        f.isLenient = false
        guard let date = f.date(from: t), f.string(from: date) == t else {
            return "«" + t + "» مش يوم موجود في التقويم."
        }
        return nil
    }

    /// Why a spend cannot be recorded on this day, or nil when it can.
    static func problem(date: String, periodStart: String) -> String? {
        let day = date.trimmingCharacters(in: .whitespaces)
        let start = periodStart.trimmingCharacters(in: .whitespaces)
        // اليوم الأول: تاريخ مشوّه ما بيعديش من هنا، ولو الشهر لسه ما اتقراش
        if let wrong = dayProblem(day) { return wrong }
        guard !day.isEmpty, !start.isEmpty else { return nil }
        // ISO days sort as text, which is why the books keep them that way
        guard day < start else { return nil }
        return "التاريخ " + day + " قبل بداية الشهر الحالي (" + start + ") — الشهر ده مقفول، "
            + "والفلوس مابتمشيش فيه. اختار تاريخ من الشهر الحالي."
    }
}
