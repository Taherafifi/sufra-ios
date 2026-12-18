import Foundation

/// عدّ الخزنة: what a recorded count knows about itself.
///
/// The count was a bare number in the document (`count`), so every screen that showed a difference
/// compared it with the drawer **as it stands now**. A count taken on the 10th with the book at
/// 500, then a 50-pound payment on the 12th, read as a 70-pound shortage — when the drawer was 20
/// short at the moment it was counted and the book had moved 50 after that. The record now carries
/// the figure the books expected when it was taken (`countExp`) and the day (`countD`), and the
/// comparison is against that figure.
///
/// A count recorded before this was kept has no expected figure. There is nothing to compare it
/// with, so nothing is shown: comparing it with the drawer now would invent a difference that
/// never existed.
enum CountRecord {

    struct Saved {
        /// what the drawer held when it was counted
        let counted: Double
        /// what the books expected the drawer to hold at that moment; nil on a count recorded
        /// before this was kept
        let expected: Double?
        /// the day the count was taken, empty when the record does not say
        let day: String
    }

    struct Comparison {
        /// counted − expected. nil when the expected figure was never recorded
        let diff: Double?
        /// how much the drawer moved after the count was taken. nil when it cannot be known
        let movedSince: Double?
        /// what the screen says, in the book's own words
        let message: String
    }

    /// The recorded count, or nil when the document holds none.
    static func read(_ raw: [String: Any]) -> Saved? {
        guard let counted = number(raw["count"]) else { return nil }
        return Saved(counted: counted,
                     expected: number(raw["countExp"]),
                     day: (raw["countD"] as? String) ?? "")
    }

    /// The count against what the books expected when it was taken, and how far the book has moved
    /// since.
    static func comparison(_ saved: Saved, bookNow: Double) -> Comparison {
        let counted = NumberText.plain(saved.counted)
        let day = saved.day.isEmpty ? "" : " يوم " + saved.day

        guard let expected = saved.expected else {
            return Comparison(diff: nil, movedSince: nil,
                              message: "العدّ " + counted + day
                                  + " — الدفتر وقت العدّ مش مسجّل، فمفيش فرق بيتحسب. "
                                  + "سجّل عدّ جديد عشان تقارن.")
        }

        let diff = rd(saved.counted - expected)
        let moved = rd(bookNow - expected)

        var message = "العدّ " + counted + day + " والدفتر وقت العدّ " + NumberText.plain(expected)
        if abs(diff) < 0.005 {
            message += " — مطابق."
        } else if diff < 0 {
            message += " — ناقص " + NumberText.plain(abs(diff)) + "."
        } else {
            message += " — زيادة " + NumberText.plain(diff) + "."
        }
        if abs(moved) >= 0.005 {
            message += moved > 0
                ? " والدفتر زاد " + NumberText.plain(moved) + " بعد العدّ."
                : " والدفتر نقص " + NumberText.plain(abs(moved)) + " بعد العدّ."
        }
        return Comparison(diff: diff, movedSince: moved, message: message)
    }

    private static func number(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String {
            let t = s.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespaces)
            return t.isEmpty ? nil : Double(t)
        }
        return nil
    }

    private static func rd(_ v: Double) -> Double { (v * 100).rounded() / 100 }
}
