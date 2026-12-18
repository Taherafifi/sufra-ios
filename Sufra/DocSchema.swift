import Foundation

/// Which shape of document this build writes (item 40).
///
/// The document carried no number, so nothing could tell an old one from one a newer build wrote.
/// Every write now stamps `schema`. An old document without the number reads as 0 and keeps
/// working: there is no migration, because the reader already tolerates the rows it does not
/// understand (items 77ب، 77ج) and nothing in the shape changed for it. What the number buys is
/// the other direction — a document written by a build that knows a shape this one does not is
/// refused instead of being written over, which is the only way a document gets damaged without
/// anyone noticing.
enum DocSchema {
    /// The shape this build writes. 1 is the first one that carries a number at all.
    static let current = 1

    /// The number in the document, or 0 for one written before there was a number.
    static func of(_ doc: [String: Any]) -> Int {
        if let n = doc["schema"] as? Int { return n }
        if let n = doc["schema"] as? NSNumber { return n.intValue }
        if let s = doc["schema"] as? String { return Int(parseNumber(s)) }
        return 0
    }

    /// The document as this build writes it: the number is set, and never lowered.
    static func stamped(_ doc: [String: Any]) -> [String: Any] {
        var out = doc
        out["schema"] = max(of(doc), current)
        return out
    }

    /// True when the document was written by a build that knows a shape this one does not.
    static func tooNew(_ doc: [String: Any]) -> Bool { of(doc) > current }

    /// Why a write did not happen, in a sentence, when the document is newer than this build.
    static let tooNewNote = "المستند ده مكتوب بنسخة أحدث من التطبيق اللي معاك، فمش هكتب فوقه. "
        + "حدّث التطبيق الأول."
}
