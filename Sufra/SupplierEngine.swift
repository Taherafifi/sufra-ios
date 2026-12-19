import Foundation

/// المورد: a name the books carry, not a row of its own.
///
/// A supplier exists because something was written with his name on it — a purchase, a payment, or an
/// opening debt. So his name lives on every one of those rows, and the three things that can happen to
/// him are the three things that can happen to a name:
///
///   - **rename**: the same supplier, written right. Every row that carries the old name is rewritten,
///     so no debt is left behind under a name nobody will look at again.
///   - **delete**: only when he has no movements at all — a name typed by mistake. A supplier with a
///     purchase behind him is not deleted: the purchase would lose the name it is owed to.
///   - **archive**: he left, or he is not dealt with any more. He stops being offered in the picker and
///     on the suppliers screen, and his history keeps his name — the money still owed to him is still
///     owed, and the report still reads.
enum SupplierEngine {

    /// Where the archived names live on the document.
    static let archiveKey = "supArc"

    // MARK: reading

    static func archived(_ raw: [String: Any]) -> [String] {
        ((raw[archiveKey] as? [Any]) ?? []).compactMap { $0 as? String }
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    static func isArchived(_ raw: [String: Any], _ name: String) -> Bool {
        archived(raw).contains(name)
    }

    /// Every row that carries his name, counted by where it lives.
    static func rows(_ raw: [String: Any], name: String) -> (buys: Int, spends: Int, debts: Int) {
        let buys = ((raw["buys"] as? [[String: Any]]) ?? []).filter { text($0, "who") == name }.count
        // a settle's own line is named after the officer who left, not after a supplier: rewriting it
        // would move an officer's money onto a supplier with the same name
        let spends = ((raw["sp"] as? [[String: Any]]) ?? [])
            .filter { text($0, "who") == name && text($0, "k") != "settle" }.count
        let debts = ((raw["odebt"] as? [[String: Any]]) ?? []).filter { text($0, "who") == name }.count
        return (buys, spends, debts)
    }

    /// A debt row with a figure on it is a movement too: it was money the mess owed before the app.
    static func hasOwedDebt(_ raw: [String: Any], name: String) -> Bool {
        ((raw["odebt"] as? [[String: Any]]) ?? [])
            .contains { text($0, "who") == name && number($0, "a") > 0.005 }
    }

    static func hasHistory(_ raw: [String: Any], name: String) -> Bool {
        let r = rows(raw, name: name)
        return r.buys > 0 || r.spends > 0 || hasOwedDebt(raw, name: name)
    }

    // MARK: rename

    static func renameProblem(_ raw: [String: Any], from: String, to: String) -> String? {
        let old = from.trimmingCharacters(in: .whitespaces)
        let new = to.trimmingCharacters(in: .whitespaces)
        if old.isEmpty { return "مفيش مورد بالاسم ده." }
        if new.isEmpty { return "اكتب الاسم الجديد." }
        if new == old { return "الاسم هو هو." }
        if !isSupplier(raw, old) { return "مفيش مورد بالاسم ده." }
        // two names that become one would add two debts together with nothing saying they were ever
        // separate: the figure would be right and the story wrong
        if isSupplier(raw, new) { return "فيه مورد تاني اسمه «" + new + "» — اختار اسم غيره." }
        return nil
    }

    static func renamed(_ raw: [String: Any], from: String, to: String) -> [String: Any]? {
        guard renameProblem(raw, from: from, to: to) == nil else { return nil }
        let new = to.trimmingCharacters(in: .whitespaces)
        var out = raw
        out["buys"] = renamedRows(raw["buys"], key: "who", from: from, to: new)
        let spends = ((raw["sp"] as? [[String: Any]]) ?? []).map { row -> [String: Any] in
            guard text(row, "who") == from, text(row, "k") != "settle" else { return row }
            var copy = row
            copy["who"] = new
            return copy
        }
        out["sp"] = spends
        out["odebt"] = renamedRows(raw["odebt"], key: "who", from: from, to: new)
        if isArchived(raw, from) {
            var names = archived(raw).filter { $0 != from }
            names.append(new)
            out[archiveKey] = names
        }
        return out
    }

    private static func renamedRows(_ value: Any?, key: String, from: String, to: String) -> [[String: Any]] {
        ((value as? [[String: Any]]) ?? []).map { row -> [String: Any] in
            guard text(row, key) == from else { return row }
            var copy = row
            copy[key] = to
            return copy
        }
    }

    // MARK: delete

    static func deleteProblem(_ raw: [String: Any], name: String) -> String? {
        let clean = name.trimmingCharacters(in: .whitespaces)
        if clean.isEmpty { return "مفيش مورد بالاسم ده." }
        if !isSupplier(raw, clean) { return "مفيش مورد بالاسم ده." }
        if hasHistory(raw, name: clean) {
            return "«" + clean + "» عليه حركات، فمايتشالش: مشترياته ودفعاته هتفضل بلا اسم. "
                + "أرشفه بدل ما تمسحه — بيختفي من القوايم وتاريخه يفضل باسمه."
        }
        return nil
    }

    static func deleted(_ raw: [String: Any], name: String) -> [String: Any]? {
        guard deleteProblem(raw, name: name) == nil else { return nil }
        let clean = name.trimmingCharacters(in: .whitespaces)
        var out = raw
        out["odebt"] = ((raw["odebt"] as? [[String: Any]]) ?? []).filter { text($0, "who") != clean }
        out[archiveKey] = archived(raw).filter { $0 != clean }
        return out
    }

    // MARK: archive

    static func archiveProblem(_ raw: [String: Any], name: String) -> String? {
        let clean = name.trimmingCharacters(in: .whitespaces)
        if clean.isEmpty { return "مفيش مورد بالاسم ده." }
        if !isSupplier(raw, clean) { return "مفيش مورد بالاسم ده." }
        if isArchived(raw, clean) { return "«" + clean + "» متأرشف أصلاً." }
        if !hasHistory(raw, name: clean) {
            return "«" + clean + "» مالوش حركات، فمفيش حاجة تتأرشف — امسحه."
        }
        return nil
    }

    static func archivedDoc(_ raw: [String: Any], name: String) -> [String: Any]? {
        guard archiveProblem(raw, name: name) == nil else { return nil }
        var out = raw
        var names = archived(raw)
        names.append(name.trimmingCharacters(in: .whitespaces))
        out[archiveKey] = names
        return out
    }

    static func restoreProblem(_ raw: [String: Any], name: String) -> String? {
        isArchived(raw, name) ? nil : "«" + name + "» مش متأرشف."
    }

    static func restoredDoc(_ raw: [String: Any], name: String) -> [String: Any]? {
        guard restoreProblem(raw, name: name) == nil else { return nil }
        var out = raw
        out[archiveKey] = archived(raw).filter { $0 != name }
        return out
    }

    // MARK: plumbing

    /// A name the books know: on a purchase, a payment, a debt row, or already archived.
    static func isSupplier(_ raw: [String: Any], _ name: String) -> Bool {
        let r = rows(raw, name: name)
        return r.buys > 0 || r.spends > 0 || r.debts > 0 || isArchived(raw, name)
    }

    private static func text(_ row: [String: Any], _ key: String) -> String {
        (row[key] as? String) ?? ""
    }

    private static func number(_ row: [String: Any], _ key: String) -> Double {
        if let d = row[key] as? Double { return d }
        if let n = row[key] as? NSNumber { return n.doubleValue }
        return 0
    }
}
