import Foundation

/// صرف: goods that leave the store without money changing hands.
///
///   رصيد الصرف = اللي اتسجل صرف − اللي استُخدم في وجبات مصدرها «صرف»
///   الفعلي = الرصيد + الجرد
///
/// An issue costs the Mays nothing by itself, so it never enters a meal's cost; it only
/// moves goods out of the store.
enum IssueEngine {

    struct Row: Identifiable {
        let id: String
        let item: String
        let unit: String
        /// اللي اتسجل صرف
        let issued: Double
        /// اللي استُخدم في وجبات مصدرها «صرف»
        let usedInMeals: Double
        /// اللي هلك من مخزن الصرف: كمية بصفر فلوس
        let spoiled: Double
        /// اللي اتاكل وهلك أكتر من اللي اتصرف: كمية مالهاش وجود، مابتتحسبش في الرصيد
        let overUsed: Double
        /// الرصيد، ومابينزلش تحت الصفر: مخزن مابيطلعش منه حاجة مش فيه
        let balance: Double
        /// الجرد
        let counted: Double

        /// الفعلي = الرصيد + الجرد
        var actual: Double { balance + counted }

        var isEmpty: Bool { abs(balance) < 0.005 }
    }

    static func kindLabel(_ kind: String) -> String {
        switch kind {
        case "m": return "نثريات"
        case "mm": return "نثريات على الوجبة"
        case "gas": return "أنبوبة غاز من الصرف"
        default: return "أكل"
        }
    }

    /// How much of an item the meals took from the issue side. A meal records the quantity
    /// it used in the same unit the issue was written in, so the quantities add directly.
    ///
    /// The months that closed left their meals behind — the close archives them and keeps their
    /// total in `usedI`, the way `used` carries what the store gave. So the figure is the carried
    /// total plus what this month's meals have taken. Without it the kitchen's balance came back
    /// to the whole issued quantity the moment a month closed.
    static func usedInMeals(_ doc: BattalionData, item: String) -> Double {
        var total = doc.usedI[item] ?? 0
        for meal in doc.meals {
            for ing in meal.ings where ing.s == "i" && ing.n == item {
                total += ing.use ?? ing.q ?? 0
            }
        }
        return total
    }

    /// What spoiled out of the issue store. A quantity with no money in it: those goods were paid
    /// for when they were bought, so the loss is goods and not pounds — and it moves the balance
    /// once, because the row stays in the document and nothing folds it away.
    static func spoiled(_ doc: BattalionData, item: String) -> Double {
        doc.waste
            .filter { $0.src == "i" && $0.item == item }
            .reduce(0.0) { $0 + $1.qty }
    }

    static func rows(_ doc: BattalionData) -> [Row] {
        var order: [String] = []
        var issued: [String: Double] = [:]
        var units: [String: String] = [:]

        // every issue the document holds, not only this month's. A close never deletes an issue
        // row, so reading one period made the balance drop to zero on every screen the day the
        // month closed — the goods were still in the kitchen and nothing said they had moved.
        for issue in doc.issues where !issue.item.isEmpty {
            if issued[issue.item] == nil { order.append(issue.item) }
            issued[issue.item, default: 0] += issue.qty
            if units[issue.item] == nil || units[issue.item]!.isEmpty { units[issue.item] = issue.unit }
        }
        for meal in doc.meals {
            for ing in meal.ings where ing.s == "i" {
                if issued[ing.n] == nil { order.append(ing.n) }
                if units[ing.n] == nil || units[ing.n]!.isEmpty { units[ing.n] = "" }
            }
        }
        for waste in doc.waste where waste.src == "i" && !waste.item.isEmpty {
            if issued[waste.item] == nil { order.append(waste.item) }
            if units[waste.item] == nil || units[waste.item]!.isEmpty { units[waste.item] = "" }
        }

        return order.map { item in
            let unit = units[item] ?? ""
            let used = usedInMeals(doc, item: item)
            let spoiledQty = spoiled(doc, item: item)
            let total = issued[item] ?? 0
            // the issued store's own count (`adjI`). The store's count (`adj`) is already applied
            // by StockEngine to the store's quantity, so reading it here applied one count to both
            // stores and made the same shortage show twice.
            let counted = doc.adjI[item] ?? 0
            let left = rd(total - used - spoiledQty)
            return Row(id: item, item: item, unit: unit, issued: total,
                       usedInMeals: used, spoiled: spoiledQty,
                       overUsed: max(0, -left), balance: max(0, left), counted: counted)
        }
    }

    private static func rd(_ v: Double) -> Double { (v * 100).rounded() / 100 }

    static func balance(_ doc: BattalionData, item: String) -> Double {
        rows(doc).first { $0.item == item }?.balance ?? 0
    }

    /// The kitchen picks from what it has used lately: the last few issued items, newest
    /// first, so the common ones are one tap away.
    static func recentItems(_ doc: BattalionData, limit: Int = 5) -> [String] {
        var seen: [String] = []
        for issue in doc.issues.reversed() where issue.per == doc.per {
            if !seen.contains(issue.item) { seen.append(issue.item) }
            if seen.count == limit { break }
        }
        return seen
    }
}

extension IssueEngine {

    /// What editing an issue does to the store's `used` map, or why it cannot be done.
    ///
    /// The store comes down by `used`, and `used` is written once, when the issue is recorded. An edit
    /// that only rewrote the row left the shelf where it was: an issue edited from 3 to 10 kept the
    /// store short by 3, and one edited down to 1 kept it short by 3 as well — the same pounds in the
    /// wrong place with nothing saying so.
    static func editedUsed(_ doc: BattalionData, old: Issue, item: String, unit: String,
                           qty: Double, kind: String) -> (used: [String: Double]?, problem: String?) {
        var used = doc.used
        let store = StockEngine.compute(doc)
        func storeAmount(_ name: String, _ unit: String, _ amount: Double) -> (String, Double)? {
            guard let line = store.lines.first(where: { $0.name == name }),
                  let q = Units.convert(amount, from: unit, to: line.unit) else { return nil }
            return (line.name, q)
        }
        // the old issue is given back first: the shelf the new figure is measured against must not
        // still be short by the figure it is replacing
        var givenBack = (name: "", qty: 0.0)
        if old.kind != "m", let back = storeAmount(old.item, old.unit, old.qty) {
            used[back.0] = max(0, (used[back.0] ?? 0) - back.1)
            givenBack = back
        }
        guard kind != "m" else { return (used, nil) }
        guard qty > 0 else { return (nil, "اكتب الكمية اللي اتصرفت") }
        guard let line = store.lines.first(where: { $0.name == item }) else {
            return (nil, "الصنف ده مش في المخزون، فمفيش حاجة تتصرف منه.")
        }
        guard let converted = Units.convert(qty, from: unit, to: line.unit) else {
            return (nil, "الوحدة «" + unit + "» مش بتتحول لـ«" + line.unit + "».")
        }
        let available = line.qty + (givenBack.name == line.name ? givenBack.qty : 0)
        guard converted <= available + 0.0001 else {
            return (nil, "«" + line.name + "»: الصرف " + NumberText.plain(converted)
                + " والمتاح " + NumberText.plain(max(0, available))
                + " في المخزون — سجّل مشتريات أو سجّلها كمخزون الأول.")
        }
        used[line.name] = (used[line.name] ?? 0) + converted
        return (used, nil)
    }

    /// What recording an issue takes out of the store, in the store's own unit.
    ///
    /// The incidental store (`kind == "m"`) has its own inventory and its own count, so it takes
    /// nothing from here. Anything else is a transfer: the row feeds the kitchen's store and this
    /// figure leaves the store, so the two together still add up to what was there before.
    static func stockOut(_ doc: BattalionData, item: String, unit: String, qty: Double,
                         kind: String) -> (used: (name: String, qty: Double)?, problem: String?) {
        guard kind != "m" else { return (nil, nil) }
        guard qty > 0 else { return (nil, "اكتب الكمية اللي اتصرفت") }
        guard let line = StockEngine.compute(doc).lines.first(where: { $0.name == item }) else {
            return (nil, "الصنف ده مش في المخزون، فمفيش حاجة تتصرف منه.")
        }
        guard let converted = Units.convert(qty, from: unit, to: line.unit) else {
            return (nil, "الوحدة «" + unit + "» مش بتتحول لـ«" + line.unit + "».")
        }
        // A shelf cannot give what it does not hold: 80 out of 70 is not a transfer, it is a quantity
        // invented on the way. The meals path refuses the same over-draw with the same words, and a
        // sheet that accepted it left the store short by goods nobody ever bought.
        guard converted <= line.qty + 0.0001 else {
            return (nil, "«" + line.name + "»: الصرف " + NumberText.plain(converted)
                + " والمتاح " + NumberText.plain(max(0, line.qty))
                + " في المخزون — سجّل مشتريات أو سجّلها كمخزون الأول.")
        }
        return ((line.name, converted), nil)
    }
}

