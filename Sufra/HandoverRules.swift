import Foundation

/// التسليم: the rules a handover has to pass before it is written.
///
/// Kept apart from `HandoverEngine` so they can be tested without the balance engine, which the
/// local harness cannot build. Two things used to get through:
///
/// - a handover of **zero** was recorded as a handover and moved nothing: the report said money
///   changed hands and the custody stayed exactly where it was;
/// - an **empty recipient** was read as «رجعت للخزنة», so a field nobody filled put the money back
///   in the till on its own.
enum HandoverRules {

    static let drawer = "الخزنة"

    /// Why this handover cannot be recorded, or nil when it can.
    static func problem(from: String, to: String, given: Double) -> String? {
        let f = from.trimmingCharacters(in: .whitespaces)
        let t = to.trimmingCharacters(in: .whitespaces)
        if f.isEmpty { return "اختار مين بيسلّم." }
        if t.isEmpty { return "اختار مين استلم — الخزنة اختيار، مش خانة فاضية." }
        if f == t { return "مينفعش يسلّم لنفسه." }
        if !(given > 0.005) { return "اكتب المبلغ اللي اتسلّم — التسليم بصفر ما بينقلش فلوس." }
        return nil
    }
}
