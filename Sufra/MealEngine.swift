import Foundation

/// Port of the web app's meal labels, per-head figures and guest lines
/// (phOf, portions, kind, TN, gasCost).
struct MealRow {
    let meal: Meal
    let total: Double
    let perHead: Double
    let portions: Double
    let kind: String
}

enum MealEngine {

    /// Same labels as the web app's TN map.
    static let types = ["b", "l", "d"]

    static func typeLabel(_ t: String) -> String {
        switch t {
        case "b": return "فطار"
        case "d": return "عشاء"
        default: return "غداء"
        }
    }

    static func gasCost(_ m: Meal) -> Double { (m.gasCents ?? 0) / 100 }

    /// What the meal costs the period: the food plus any gas already charged to it.
    static func total(_ m: Meal) -> Double { m.total + gasCost(m) }

    /// Where the ingredients came from: صرف، مشتريات، ميكس، or a flat cost.
    static func kind(_ m: Meal) -> String {
        let ings = m.ings
        if ings.isEmpty { return m.total > 0 ? "تكلفة جاهزة" : "" }
        let issued = ings.contains { $0.s == "i" }
        let bought = ings.contains { $0.s != "i" }
        if issued && bought { return "ميكس" }
        if issued { return "صرف" }
        return "مشتريات"
    }

    /// The line the web app prints under a meal for its guests.
    static func guestLine(_ m: Meal) -> String {
        guard let g = m.guest, g.n > 0 else { return "" }
        let amount = g.n * FinanceEngine.perHead(m)
        switch g.mode {
        case "f": return "ضيوف مش تابعين لحد: \(NumberText.plain(amount)) جنيه على الميس"
        case "c": return "ضيوف بيدفعوا كاش: \(NumberText.plain(amount)) جنيه بتدخل الخزنة"
        default: return "ضيوف على المضيف: \(NumberText.plain(amount)) جنيه على حسابه"
        }
    }

    static func rows(_ doc: BattalionData) -> [MealRow] {
        doc.meals.map { m in
            MealRow(meal: m,
                    total: total(m),
                    perHead: FinanceEngine.perHead(m),
                    portions: FinanceEngine.portions(m),
                    kind: kind(m))
        }
        .sorted { $0.meal.date > $1.meal.date }
    }

    /// Period totals for the meals header.
    static func summary(_ doc: BattalionData) -> (count: Int, cost: Double, portions: Double, average: Double) {
        let cost = doc.meals.reduce(0.0) { $0 + total($1) }
        let portions = doc.meals.reduce(0.0) { $0 + FinanceEngine.portions($1) }
        let average = portions > 0 ? cost / portions : 0
        return (doc.meals.count, cost, portions, average)
    }

    /// Ingredients written on the meal, as one readable line.
    static func ingredientsLine(_ m: Meal) -> String {
        if m.ings.isEmpty { return "تكلفة جاهزة" }
        return m.ings.map { i in
            let qty = i.use ?? i.q ?? 0
            return i.n + " " + NumberText.plain(qty) + (i.b == "c" ? " قطعة" : "")
        }.joined(separator: "، ")
    }

    /// What the meal takes out of stock, by item and source, the way addMeal()
    /// checks availability before it saves.
    static func stockNeed(_ m: Meal) -> [String: Double] {
        var need: [String: Double] = [:]
        for i in m.ings {
            need[i.s + "|" + i.n, default: 0] += (i.use ?? i.q ?? 0)
        }
        return need
    }
}
