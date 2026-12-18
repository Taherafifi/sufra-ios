import Foundation

/// إرسال الكشوف: the per-officer «اتبعت» mark the month close's step reads. The web app keeps a
/// `sent` map on the document — one stamp per officer — and the close counts it, so the step means
/// something instead of being a box anyone can tick. This is the same map.
enum StatementsEngine {

    /// What the document records when a statement goes out: a date and a time, which is what the
    /// officer's row shows afterwards.
    static func stamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }

    /// The marks already on the document.
    static func sent(_ raw: [String: Any]) -> [String: String] {
        guard let map = raw["sent"] as? [String: Any] else { return [:] }
        var out: [String: String] = [:]
        for (key, value) in map {
            if let text = value as? String { out[key] = text }
        }
        return out
    }

    /// The file one officer's statement is written to. A statement is a private paper and two
    /// officers can carry the same name: the name alone put both on one file, so the second write
    /// replaced the first while both rows still pointed at it. The id keeps them apart.
    static func fileName(name: String, officerID: String) -> String {
        let clean = name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = ["كشف", clean, String(officerID.suffix(8))].filter { !$0.isEmpty }
        return parts.joined(separator: "-") + ".pdf"
    }

    /// The officers whose statement has not been marked yet, in the document's own order.
    static func left(officers: [Officer], sent: [String: String]) -> [Officer] {
        officers.filter { sent[$0.id] == nil }
    }

    /// The count line the screen shows: how many are still owed a statement, or «تمام».
    static func headline(officers: [Officer], sent: [String: String]) -> String {
        let left = left(officers: officers, sent: sent).count
        if officers.isEmpty { return "مفيش ضباط." }
        return left == 0 ? "تمام — كل الكشوف اتبعتت" : "\(left) لسه"
    }

    /// The document with one officer marked, keeping everyone else's mark.
    static func marked(_ raw: [String: Any], officerID: String, stamp: String) -> [String: Any] {
        var out = raw
        var map = out["sent"] as? [String: Any] ?? [:]
        map[officerID] = stamp
        out["sent"] = map
        return out
    }

    /// Taking a mark back, for when it was pressed by mistake.
    static func cleared(_ raw: [String: Any], officerID: String) -> [String: Any] {
        var out = raw
        var map = out["sent"] as? [String: Any] ?? [:]
        map.removeValue(forKey: officerID)
        out["sent"] = map
        return out
    }
}
