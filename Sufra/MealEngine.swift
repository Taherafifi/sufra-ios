import Foundation

/// Port of the web app's meal labels, per-head figures and guest lines
/// (phOf, portions, kind, TN, gasCost).
struct MealRow {
    let meal: Meal
    /// food + gas: what the meal cost the period in total
    let total: Double
    /// food only: the money that gets split between the people who ate
    let food: Double
    let gas: Double
    /// food ÷ portions, from the rule below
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

    /// THE RULE, in one place, used by every screen:
    ///
    /// 1. The money split between people is the FOOD cost only. Gas is not part
    ///    of it: a cylinder is charged to the officers by their share of it, not
    ///    through a meal.
    /// 2. It is split over everyone who actually ate: the officers present plus
    ///    every guest, whatever the guest does (pays cash, free, or on a host).
    ///    A guest ate a portion, so a guest is a portion.
    /// 3. A supported (مدعومة) meal costs the officers nothing: its per-portion
    ///    figure is zero, while its food cost still counts as spent money.
    ///
    /// So: perPortion × portions == food cost, for every meal, always.
    static func perPortion(_ m: Meal) -> Double {
        if m.sub { return 0 }
        return m.total / max(1, portions(m))
    }

    static func portions(_ m: Meal) -> Double { FinanceEngine.portions(m) }

    /// Food only.
    static func foodCost(_ m: Meal) -> Double { m.total }

    static func gasCost(_ m: Meal) -> Double { (m.gasCents ?? 0) / 100 }

    /// What the guests cost, split by who bears it.
    static func guestSplit(_ m: Meal) -> (cash: Double, free: Double, hosted: Double) {
        guard let g = m.guest, g.n > 0, !m.sub else { return (0, 0, 0) }
        let amount = g.n * perPortion(m)
        switch g.mode {
        case "c": return (amount, 0, 0)
        case "f": return (0, amount, 0)
        default: return (0, 0, amount)
        }
    }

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
                    food: foodCost(m),
                    gas: gasCost(m),
                    perHead: perPortion(m),
                    portions: portions(m),
                    kind: kind(m))
        }
        .sorted { $0.meal.date > $1.meal.date }
    }

    /// Period totals for the meals header.
    /// count, food cost, gas charged, portions, and the average per portion
    /// (food ÷ portions, the same rule as a single meal).
    static func summary(_ doc: BattalionData) -> (count: Int, cost: Double, gas: Double,
                                                  portions: Double, average: Double) {
        let food = doc.meals.reduce(0.0) { $0 + foodCost($1) }
        let gas = doc.meals.reduce(0.0) { $0 + gasCost($1) }
        let portions = doc.meals.reduce(0.0) { $0 + portions($1) }
        let average = portions > 0 ? food / portions : 0
        return (doc.meals.count, food, gas, portions, average)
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
