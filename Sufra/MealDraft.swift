import Foundation

/// The meal form state, kept out of the screen file so the rules that decide whether a meal
/// can be saved are testable without SwiftUI. Nothing here draws anything.

struct MealDraft {
    init() {}

    /// The form opened on a meal that already exists: every field comes back the way it was
    /// written, so an edit starts from the meal and not from an empty page.
    init(meal: Meal) {
        date = meal.date
        type = meal.t
        name = meal.name
        eaters = Set(meal.eaters)
        sub = meal.sub
        if let guest = meal.guest {
            guestCount = guest.n > 0 ? NumberText.plain(guest.n) : ""
            guestMode = guest.mode.isEmpty ? "f" : guest.mode
            host = guest.host
            guestWho = guest.who
        }
        if let cents = meal.gasCents, cents > 0 {
            gasAmount = NumberText.plain(cents / 100)
        }
        lines = meal.ings.map { ing in
            var line = Line()
            line.n = ing.n
            let qty = ing.use ?? ing.q ?? 0
            line.q = qty > 0 ? NumberText.plain(qty) : ""
            line.p = ing.p > 0 ? NumberText.plain(ing.p) : ""
            line.s = ing.s.isEmpty ? "b" : ing.s
            line.pieces = ing.b == "c"
            return line
        }
        if meal.ings.isEmpty {
            flatTotal = NumberText.plain(meal.total)
        }
    }

    var date = ""
    var type = "l"
    var name = ""
    var eaters: Set<String> = []
    var sub = false
    var guestCount = ""
    /// f = on the mess, c = cash, o = on the host
    var guestMode = "f"
    var host = ""
    var guestWho = ""
    var flatTotal = ""
    /// what this meal burned from the open cylinder, in pounds
    var gasAmount = ""
    var lines: [Line] = []

    struct Line: Identifiable {
        let id = UUID()
        var n = ""
        var q = ""
        var p = ""
        /// b = stock, i = issued
        var s = "b"
        var pieces = false
    }

    /// A negative line is a figure the screen names in its own sentence («بالسالب»), so this box
    /// reads the sign instead of refusing it as unreadable. «1,5» is still refused.
    func num(_ s: String) -> Double { NumberField.signed(s) ?? 0 }

    /// The sentence that stops the save when a box holds something that is not a figure, or nil
    /// when every box is readable (item 44). A blank box stays blank: the flat total is empty while
    /// the lines carry the meal, and a line with no quantity is a line nobody filled in.
    var figureProblem: String? {
        for line in lines where !line.n.isEmpty {
            let qty = NumberField.read(line.q).take("كمية \(line.n)", .optional)
            if let why = qty.sentence { return why }
            let price = NumberField.read(line.p).take("سعر \(line.n)", .optional)
            if let why = price.sentence { return why }
        }
        for (text, label) in [(flatTotal, "تكلفة الوجبة"), (gasAmount, "غاز الوجبة"),
                              (guestCount, "عدد الضيوف")] {
            let taken = NumberField.read(text).take(label, .optional)
            if let why = taken.sentence { return why }
        }
        return nil
    }

    var total: Double {
        let used = lines.filter { !$0.n.isEmpty && num($0.q) > 0 }
        if used.isEmpty { return num(flatTotal) }
        // ١٦١-٤ — سطر الصرف بيدخل بصفر، مش بسعره
        return used.reduce(0.0) { $0 + MealEngine.lineCost(source: $1.s, qty: num($1.q), price: num($1.p)) }
    }

    /// the meal's gas in piastres, the unit the document stores
    var gasCents: Double { (num(gasAmount) * 100).rounded() }

    var guestN: Double { max(0, floor(num(guestCount))) }

    var portions: Double { Double(eaters.count) + guestN }

    var perHead: Double {
        if sub { return 0 }
        return MealEngine.perHead(total: total, units: portions)
    }

    /// What a supported meal costs each officer: the Mays carries the cost and every officer on
    /// the books takes an equal share of it, the way BalanceEngine.accounts divides the subsidy.
    func subsidyEach(officers: Double) -> Double {
        guard sub, officers > 0 else { return 0 }
        return total / officers
    }
}
