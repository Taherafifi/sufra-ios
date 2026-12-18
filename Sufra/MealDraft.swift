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

    func num(_ s: String) -> Double {
        let t = s.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "\u{066B}", with: ".")
            .replacingOccurrences(of: "\u{066C}", with: "")
            .replacingOccurrences(of: ",", with: "")
        return Double(t) ?? 0
    }

    var total: Double {
        let used = lines.filter { !$0.n.isEmpty && num($0.q) > 0 }
        if used.isEmpty { return num(flatTotal) }
        return used.reduce(0.0) { $0 + num($1.q) * num($1.p) }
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
