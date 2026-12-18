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
        /// الرصيد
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
    static func usedInMeals(_ doc: BattalionData, item: String) -> Double {
        doc.meals.reduce(0.0) { total, meal in
            meal.ings.reduce(total) { sum, ing in
                guard ing.s == "i", ing.n == item else { return sum }
                return sum + (ing.use ?? ing.q ?? 0)
            }
        }
    }

    static func rows(_ doc: BattalionData) -> [Row] {
        var order: [String] = []
        var issued: [String: Double] = [:]
        var units: [String: String] = [:]

        for issue in doc.issues where issue.per == doc.per {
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

        return order.map { item in
            let unit = units[item] ?? ""
            let used = usedInMeals(doc, item: item)
            let total = issued[item] ?? 0
            let counted = doc.adj[item] ?? 0
            return Row(id: item, item: item, unit: unit, issued: total,
                       usedInMeals: used, balance: total - used, counted: counted)
        }
    }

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
        return ((line.name, converted), nil)
    }
}

