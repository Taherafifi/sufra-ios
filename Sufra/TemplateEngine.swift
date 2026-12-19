import Foundation

/// وجبة محفوظة: a meal kept as a template so the same dish can be logged again without retyping
/// its ingredients. The web app keeps these in `tmpl`, one per name — saving a second meal with the
/// same name replaces the first — with the ingredient rows and the eaters it was cooked for.
struct MealTemplate: Identifiable {
    let id: String
    let name: String
    /// b = فطار, l = غداء, d = عشاء
    let type: String
    /// the meal's ingredient rows, kept exactly as the meal had them
    let ings: [[String: Any]]
    let eaters: [String]
}

enum TemplateEngine {

    static func all(_ raw: [String: Any]) -> [MealTemplate] {
        let rows = DocRows.read(raw, "tmpl").rows
        return rows.compactMap { row in
            let name = (row["name"] as? String) ?? ""
            guard !name.isEmpty else { return nil }
            return MealTemplate(id: (row["id"] as? String) ?? name,
                                name: name,
                                type: (row["t"] as? String) ?? "l",
                                ings: DocRows.read(row, "ings").rows,
                                eaters: row["eaters"] as? [String] ?? [])
        }
    }

    /// The template a meal makes. Its ingredients keep their name, quantity, price, kind and
    /// whether they are counted in pieces; the date, the guests and the gas do not travel, because
    /// a template is the dish, not the occasion.
    static func row(from meal: Meal, id: String) -> [String: Any] {
        let ings: [[String: Any]] = meal.ings.map { ing in
            var row: [String: Any] = ["n": ing.n, "s": ing.s, "p": ing.p, "b": ing.b]
            if let q = ing.q { row["q"] = q }
            if let use = ing.use { row["use"] = use }
            return row
        }
        return ["id": id,
                "name": meal.name,
                "t": meal.t,
                "ings": ings,
                "eaters": meal.eaters]
    }

    /// The template already saved under this name, or nil. Saving a second dish with the same name
    /// replaces the first (the web app's rule), so the screen asks before it does (٢٠٩).
    static func existing(_ raw: [String: Any], name: String) -> MealTemplate? {
        let wanted = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty else { return nil }
        return all(raw).first { $0.name == wanted }
    }

    /// The document with this meal saved as a template. A template of the same name is replaced,
    /// which is the web app's rule, so the list never holds two versions of one dish.
    /// Nil when the template list holds an entry nobody can read: the list is written whole, and the
    /// write would drop that entry (item 77ب).
    static func saved(_ raw: [String: Any], from meal: Meal, id: String) -> [String: Any]? {
        var out = raw
        guard var rows = DocRows.writable(out["tmpl"]) else { return nil }
        rows.removeAll { (($0["name"] as? String) ?? "") == meal.name }
        rows.append(row(from: meal, id: id))
        out["tmpl"] = rows
        return out
    }

    static func removed(_ raw: [String: Any], id: String) -> [String: Any]? {
        var out = raw
        guard var rows = DocRows.writable(out["tmpl"]) else { return nil }
        rows.removeAll { (($0["id"] as? String) ?? "") == id }
        out["tmpl"] = rows
        return out
    }

    /// What the meal form fills in from a template: the name, the type, who ate, and the
    /// ingredient lines. Quantities and prices come back as the text the fields take.
    static func fields(_ template: MealTemplate) -> (name: String, type: String, eaters: [String],
                                                     lines: [(n: String, q: String, p: String,
                                                              s: String, pieces: Bool)]) {
        let lines = template.ings.map { row -> (String, String, String, String, Bool) in
            // a row read back from the document holds numbers as NSNumber; one just built from a
            // meal holds them as Double. Both are the same figure, so read either.
            // the web app fills the form from the quantity that was bought (`x.q`), not from what
            // was consumed (`use`): a template that opened with 8 kilos while 10 were bought logged
            // the next meal short, and its cost and every eater's share came out low with it
            let qty = num(row["q"]) ?? num(row["use"]) ?? 0
            let price = num(row["p"]) ?? 0
            return ((row["n"] as? String) ?? "",
                    qty > 0 ? NumberText.plain(qty) : "",
                    price > 0 ? NumberText.plain(price) : "",
                    (row["s"] as? String) ?? "b",
                    (row["b"] as? String) == "c")
        }
        return (template.name, template.type, template.eaters, lines)
    }

    private static func num(_ value: Any?) -> Double? {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s) }
        return nil
    }
}
