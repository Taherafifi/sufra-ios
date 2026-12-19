import Foundation

/// The row a meal is written as, in one place. A new meal and an edited one have to write the same
/// fields, or the books read one of them differently from the other: the cost, the eaters, the
/// guests and the gas all feed other officers' balances.
enum MealWriter {

    /// The meal's ingredient rows as the document keeps them: name, source, quantity, unit price,
    /// and whether it is counted in pieces.
    static func ings(_ draft: MealDraft) -> [[String: Any]] {
        draft.lines
            .filter { !$0.n.trimmingCharacters(in: .whitespaces).isEmpty && draft.num($0.q) > 0 }
            .map { line in
                let q = draft.num(line.q)
                var row: [String: Any] = [
                    "n": line.n.trimmingCharacters(in: .whitespaces),
                    "s": line.s,
                    "q": q,
                    // ١٦١-٤ — الصرف بيتكتب بصفر في المستند كمان، مش بس في حساب الوجبة
                    "p": line.s == "i" ? 0 : draft.num(line.p),
                    "use": q
                ]
                if line.pieces { row["b"] = "c" }
                return row
            }
    }

    /// The eaters in the officers' own order. MealEngine.split hands the odd piastre to the last
    /// eater, so the order has to be the book's and not the order the form happened to hold — a
    /// Set, no less: the same meal edited by two people then puts the piastre on the same man.
    static func ordered(_ eaters: [String], officers: [Officer]) -> [String] {
        var rank: [String: Int] = [:]
        for (i, o) in officers.enumerated() { rank[o.id] = i }
        return eaters.enumerated()
            .sorted { (rank[$0.element] ?? Int.max, $0.offset) < (rank[$1.element] ?? Int.max, $1.offset) }
            .map { $0.element }
    }

    /// The row for a meal. `base` is the row being edited, so a field this build does not model
    /// survives the edit; a new meal passes nothing.
    static func row(draft: MealDraft, officers: [Officer], per: Double, id: String,
                    at: Double, today: String, gasCents: Int, gasCylinderID: String,
                    gasShares: [[String: Any]], base: [String: Any] = [:]) -> [String: Any] {
        let name = draft.name.trimmingCharacters(in: .whitespaces)
        let eaters = ordered(Array(draft.eaters), officers: officers)
        let guests = draft.guestN

        var guest: Any = NSNull()
        if guests > 0 {
            guest = [
                "n": guests,
                "mode": draft.guestMode,
                "host": draft.guestMode == "o" ? draft.host : "",
                "who": draft.guestWho.trimmingCharacters(in: .whitespaces)
            ]
        }

        var row = base
        row["id"] = id
        row["date"] = draft.date.isEmpty ? today : draft.date
        row["t"] = draft.type
        row["name"] = name.isEmpty ? "وجبة" : name
        row["total"] = (draft.total * 100).rounded() / 100
        row["ings"] = ings(draft)
        row["sub"] = draft.sub
        row["eaters"] = eaters
        row["en"] = eaters.map { eater in officers.first { $0.id == eater }?.name ?? "" }
        row["g"] = guest
        row["at"] = at
        row["gasShares"] = gasShares
        row["gasCylinder"] = gasCylinderID
        row["p"] = per
        if gasCents > 0 {
            row["gasCents"] = gasCents
        } else {
            row.removeValue(forKey: "gasCents")
        }
        return row
    }
}
