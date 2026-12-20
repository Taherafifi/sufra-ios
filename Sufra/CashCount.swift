import Foundation

/// جرد الخزنة: the figure the manager actually counted in the drawer, and when he counted it.
///
/// It is a fact about the drawer, not a movement. A count that matches the book moves no money, and
/// an empty drawer is counted as zero, so the figure is kept beside the book (the web app's `count`)
/// instead of only living inside a journal entry that needs a difference to exist. The month close
/// reads it: `count` is the number, `countD` the day it was taken, `countAt` the instant, and
/// `countPer` the period it belongs to. The last three are this app's own keys — the web app reads
/// `count` and ignores the rest.
enum CashCount {

    /// The figure on the document, or nil when nobody has counted. Zero is a count.
    static func value(_ raw: [String: Any]) -> Double? {
        guard let stored = raw["count"] else { return nil }
        if let d = stored as? Double { return d }
        if let i = stored as? Int { return Double(i) }
        if let s = stored as? String, !s.trimmingCharacters(in: .whitespaces).isEmpty {
            // مخزّن مش رقم مفهوم = محدش عدّ، مش عدّ بصفر (قرار 5).
            return NumberField.number(s)
        }
        return nil
    }

    /// A typed figure, or nil when the text is not one. On this field zero is a drawer somebody
    /// counted, so a typo written as zero is a count of an empty drawer and the close would gate on
    /// it — a number the app cannot read is not zero (decision 44، قرار 5).
    ///
    /// The reader is the one `NumberField` uses: «1234,5» is refused instead of being read as
    /// 12345, «١٢٣٤» is accepted the way the hint reads it, and a minus is refused on the drawer.
    static func typed(_ text: String) -> Double? {
        guard let value = NumberField.number(text), value >= 0 else { return nil }
        return value
    }

    /// The day the count was taken, empty on documents written before the day was kept.
    static func day(_ raw: [String: Any]) -> String { (raw["countD"] as? String) ?? "" }

    /// The instant it was taken, when the build that wrote it kept one.
    static func at(_ raw: [String: Any]) -> Double? {
        if let d = raw["countAt"] as? Double, d > 0 { return d }
        if let i = raw["countAt"] as? Int, i > 0 { return Double(i) }
        return nil
    }

    /// The period the count belongs to, when it was written with one.
    static func period(_ raw: [String: Any]) -> Double? {
        if let d = raw["countPer"] as? Double { return d }
        if let i = raw["countPer"] as? Int { return Double(i) }
        if let s = raw["countPer"] as? String, let d = Double(s) { return d }
        return nil
    }

    /// The document with a count recorded against a day and a period. It is written the moment the
    /// manager says what he counted, so the figure cannot be lost with the screen that typed it.
    static func recorded(_ raw: [String: Any], value: Double, day: String, at millis: Double,
                         period: Double) -> [String: Any] {
        var out = raw
        out["count"] = (value * 100).rounded() / 100
        out["countD"] = day
        out["countAt"] = millis.rounded()
        out["countPer"] = period
        return out
    }

    /// Why the count on the document cannot stand for this period's drawer, or nil when it can.
    /// A count is worth something only if it is this period's and nothing moved in the drawer after
    /// it: the drawer that was counted is not the drawer the close is about to carry.
    static func problem(_ raw: [String: Any], doc: BattalionData, today: String) -> String? {
        guard value(raw) != nil else {
            return "لسه مفيش عدّ للخزنة. سجّل اللي عدّيته من «دفتر الخزنة»."
        }
        if let per = period(raw), abs(per - doc.per) > 0.001 {
            return "العدّ اللي على المستند من فترة تانية. سجّل عدّ الفترة دي من «دفتر الخزنة»."
        }
        let day = day(raw)
        guard !day.isEmpty else {
            return "العدّ مش مكتوب معاه يوم، فمش عارف هو بعد آخر حركة ولا لأ. سجّله من «دفتر الخزنة» تاني."
        }
        if let later = lastMovement(after: day, at: at(raw), doc: doc, today: today) {
            return "فيه حركة خزنة بعد العدّ: " + later.t + " يوم " + later.d
                + ". سجّل العدّ من تاني بعدها."
        }
        return nil
    }

    /// The last row in the drawer that is later than the count: by day, and by instant when both
    /// carry one, so a row written the same day as the count only counts if it says it is later.
    private static func lastMovement(after day: String, at millis: Double?, doc: BattalionData,
                                     today: String) -> LedgerRow? {
        FinanceEngine.ledgerRows(doc, today: today).last { row in
            if row.d > day { return true }
            if row.d < day { return false }
            guard let rowAt = row.at, let countAt = millis else { return false }
            return rowAt > countAt
        }
    }
}
