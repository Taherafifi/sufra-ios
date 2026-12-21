import Foundation

/// The row a meal is written as, in one place. A new meal and an edited one have to write the same
/// fields, or the books read one of them differently from the other: the cost, the eaters, the
/// guests and the gas all feed other officers' balances.
enum MealWriter {

    /// Why this meal cannot be saved, or nil when it can.
    ///
    /// The form writes what it is given: a meal with every price left at zero, a line with a minus
    /// in it, or a date holding words all went in. A zero meal charges nobody, a negative line
    /// takes money off a man who ate, and a date the books cannot read drops the meal out of the
    /// month it belongs to — none of the three said anything at the save.
    /// `periodStart` is the open period's first day: a meal dated before it would be cooked in a
    /// month that is closed, so it is refused with the same sentence the spend screen uses.
    static func problem(_ draft: MealDraft, periodStart: String = "") -> String? {
        let used = draft.lines.filter { !$0.n.trimmingCharacters(in: .whitespaces).isEmpty && draft.num($0.q) > 0 }

        for line in draft.lines where !line.n.trimmingCharacters(in: .whitespaces).isEmpty {
            let name = line.n.trimmingCharacters(in: .whitespaces)
            if draft.num(line.q) < 0 {
                return "كمية «" + name + "» بالسالب. اكتب الكمية اللي اتاكلت."
            }
            if draft.num(line.p) < 0 {
                return "سعر «" + name + "» بالسالب. اكتب السعر اللي اتدفع."
            }
        }

        if used.isEmpty && draft.num(draft.flatTotal) <= 0 {
            return "اكتب مكونات الوجبة أو تكلفتها"
        }
        if !used.isEmpty && draft.total <= 0 {
            return "تكلفة الوجبة صفر — اكتب سعر المكونات."
        }
        if draft.gasCents < 0 {
            return "غاز الوجبة بالسالب."
        }
        if let problem = dayProblem(draft.date) { return problem }
        if let problem = SpendDates.problem(date: draft.date, periodStart: periodStart) { return problem }
        return nil
    }

    /// Why this meal cannot be cooked from what the shelves hold, or nil when it can.
    ///
    /// A meal needing more than the shelf holds is not recorded at all — not with the excess marked,
    /// not with a negative balance: nothing may say goods moved that were never there. The figure has
    /// to be on the shelf first, as a purchase or as a count that put it there.
    ///
    /// `replacing` is the meal being edited: what it already took is still subtracted from the shelf,
    /// so it is added back for the comparison — otherwise editing a meal without changing a thing
    /// would be refused against its own consumption.
    static func stockProblem(_ doc: BattalionData, draft: MealDraft, replacing old: Meal? = nil) -> String? {
        for line in draft.lines {
            let name = line.n.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            let qty = draft.num(line.q)
            guard qty > 0 else { continue }

            let shelf = MealEngine.shelf(doc, item: name)
            var available = line.s == "i" ? shelf.issued : shelf.store
            if let old {
                for ing in old.ings where ing.n == name && ing.s == line.s {
                    available += ing.use ?? ing.q ?? 0
                }
            }
            // equal is allowed: ten out of ten is a meal, and it leaves the shelf at zero
            if qty > available + 0.0001 {
                return "«" + name + "»: محتاج " + NumberText.plain(qty)
                    + " والمتاح " + NumberText.plain(available)
                    + " في " + (line.s == "i" ? "الصرف" : "المخزون")
                    + " — سجّل مشتريات أو سجّلها كمخزون الأول."
            }
        }
        return nil
    }

    /// A day the books can read: `yyyy-MM-dd`, and a day that exists. Empty is allowed and means
    /// today, which is what the form does when the field is left alone.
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
