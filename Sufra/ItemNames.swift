import Foundation

/// The names the store actually holds. Three screens take an item name as free text, and a name the
/// store does not hold is a row that charges nothing: a meal whose ingredient was never bought, or a
/// صرف of a thing that is not on the shelf. Catching it where it is typed is the only place the sentence
/// can name the word that is wrong and the screen that fixes it — at the save it is already too late to
/// say which word.
enum ItemNames {

    /// Food names: everything the stock lines know, which is what was bought and what was counted in.
    static func food(_ doc: BattalionData) -> Set<String> {
        Set(StockEngine.compute(doc).lines.map { $0.name })
    }

    /// Incidentals names: what was bought as an incidental, what was issued, and what is on the shelf.
    static func incidentals(_ doc: BattalionData) -> Set<String> {
        var names = Set<String>()
        for b in doc.buys where b.k == "m" && !b.item.isEmpty { names.insert(b.item) }
        for i in doc.issues where i.kind == "m" && !i.item.isEmpty { names.insert(i.item) }
        for (_, item) in doc.miscStock where !item.item.isEmpty { names.insert(item.item) }
        return names
    }

    /// The first name the store does not hold, with the sentence that names it and the way out.
    /// `source` is "i" for an incidental and anything else for food, the same letters the document uses.
    static func missing(_ doc: BattalionData, names: [(name: String, source: String)]) -> String? {
        let food = food(doc)
        let incidentals = incidentals(doc)
        for entry in names {
            let name = entry.name.trimmingCharacters(in: .whitespaces)
            if name.isEmpty { continue }
            let known = entry.source == "i" ? incidentals : food
            if known.contains(name) { continue }
            return "الصنف «" + name + "» مش في المخزن، فمش هيتسجل. "
                + "اختار صنف موجود، أو سجّل المشتريات اللي بتجيب «" + name + "» الأول من «المشتريات»."
        }
        return nil
    }

    /// A meal's ingredients, as the form holds them.
    static func missingIngredient(_ doc: BattalionData, _ draft: MealDraft) -> String? {
        missing(doc, names: draft.lines.map { (name: $0.n, source: $0.s) })
    }
}

extension ItemNames {

    /// The picker's first shelf: what was bought with money, with what is left of it, the way the web
    /// app's own list shows it.
    static func foodOptions(_ doc: BattalionData) -> [(name: String, label: String)] {
        StockEngine.compute(doc).lines.map { line in
            (name: line.name,
             label: line.name + " — " + NumberText.plain(line.qty) + " " + line.unit)
        }
    }

    /// The picker's second shelf: incidentals that came in by صرف, with what is left on the shelf.
    static func issuedOptions(_ doc: BattalionData) -> [(name: String, label: String)] {
        BalanceEngine.miscInventory(doc).values
            .filter { $0.remaining > 0.005 }
            .map { row in
                (name: row.item,
                 label: row.item + " — " + NumberText.plain(row.remaining) + " " + row.unit)
            }
            .sorted { $0.name < $1.name }
    }
}
