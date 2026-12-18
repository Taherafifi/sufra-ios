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

    /// Why a spend cannot be recorded on this day, or nil when it can.
    static func problem(date: String, periodStart: String) -> String? {
        let day = date.trimmingCharacters(in: .whitespaces)
        let start = periodStart.trimmingCharacters(in: .whitespaces)
        guard !day.isEmpty, !start.isEmpty else { return nil }
        // ISO days sort as text, which is why the books keep them that way
        guard day < start else { return nil }
        return "التاريخ " + day + " قبل بداية الشهر الحالي (" + start + ") — الشهر ده مقفول، "
            + "والفلوس مابتمشيش فيه. اختار تاريخ من الشهر الحالي."
    }
}
