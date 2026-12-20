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

    /// إجمالي الوجبة ÷ الأنصبة: the figure the list prints beside the total, so the two numbers on
    /// the row agree with each other. What each man actually carries is food + his own gas share,
    /// and that is on تفاصيل الوجبة.
    var totalPerHead: Double { portions > 0.005 ? total / portions : 0 }
}

enum MealEngine {

    /// Same labels as the web app's TN map.
    static let types = ["b", "l", "d"]

    /// ١٤٤ — الوجبة الحالية بالـid. ورقة تفاصيل الوجبة بتشيل لقطة وقت الفتح، ودي بترجّع اللي في
    /// المستند دلوقتي بعد أي تعديل. وجبة اتشالت بترجع اللقطة زي ما هي.
    static func current(_ doc: BattalionData, _ meal: Meal) -> Meal {
        guard !meal.id.isEmpty else { return meal }
        return doc.meals.first { $0.id == meal.id } ?? meal
    }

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
    static func perPortion(_ m: Meal) -> Double { split(m).guestPerHead }

    /// One meal's money split over the people who ate it, in whole piastres, with the last eater
    /// taking the odd piastres. The parts add up to the meal exactly, so the mess never collects a
    /// piastre it did not spend: 320 over three eaters is 106.66, 106.66 and 106.68 — 106.67 each
    /// would collect 320.01. The odd piastres go to the last officer, the same way every other
    /// split in this app hands them out (BooksEngine.piastreShares, the cylinder, the deficit).
    struct Split {
        /// what each eater pays, in the order the eaters are listed
        let heads: [Double]
        /// what one guest pays
        let guestPerHead: Double
    }

    /// The per-head figure in whole piastres: what every portion pays but the last, which takes
    /// the odd piastres.
    static func perHead(total: Double, units: Double) -> Double {
        guard units > 0 else { return 0 }
        let cents = (total * 100).rounded()
        return (cents / units).rounded(.down) / 100
    }

    static func split(_ m: Meal) -> Split {
        let eaters = m.eaters.count
        let guests = max(0, m.guest?.n ?? 0)
        if m.sub { return Split(heads: Array(repeating: 0, count: eaters), guestPerHead: 0) }
        let units = Double(eaters) + guests
        guard units > 0 else { return Split(heads: [], guestPerHead: 0) }
        let cents = (m.total * 100).rounded()
        let base = (cents / units).rounded(.down)
        var heads = Array(repeating: base / 100, count: eaters)
        // the last eater takes the odd piastres, so the parts are the meal exactly
        if eaters > 0 { heads[eaters - 1] = (cents - base * (units - 1)) / 100 }
        // a meal with no officer on it has nobody to hand the odd piastres to, so the guests pay
        // the meal in full
        let guestPerHead = eaters > 0 ? base / 100 : m.total / guests
        return Split(heads: heads, guestPerHead: guestPerHead)
    }

    /// What one officer pays for a meal, the odd piastres included when he is the last eater.
    static func share(_ m: Meal, for officerID: String) -> Double {
        guard let i = m.eaters.firstIndex(of: officerID) else { return 0 }
        let parts = split(m)
        return i < parts.heads.count ? parts.heads[i] : 0
    }

    /// What the meal's guests cost in all, to the piastre.
    static func guestCost(_ m: Meal) -> Double {
        guard let g = m.guest, g.n > 0, !m.sub else { return 0 }
        return (g.n * split(m).guestPerHead * 100).rounded() / 100
    }

    /// Which shelf a line starts on when he picks an item: the kitchen's shelf when it holds any of
    /// it, because those goods are already paid for and spoil if they sit, and the store otherwise.
    /// It is a starting point he can change on the line — the app does not decide it for him.
    static func defaultShelf(issued: Double, store: Double) -> String {
        issued > 1e-6 ? "i" : "b"
    }

    /// What each shelf holds for one item. The picker picks with these figures and the note under
    /// the line prints them, so both read the same two numbers from one place instead of each
    /// struct keeping its own copy of the lookup.
    static func shelf(_ doc: BattalionData, item: String) -> (issued: Double, store: Double) {
        let issued = StockEngine.computeIssued(doc).lines.first { $0.name == item }?.qty ?? 0
        let store = StockEngine.compute(doc).lines.first { $0.name == item }?.qty ?? 0
        return (issued, store)
    }

    /// What the guests at a subsidised meal paid in cash.
    ///
    /// A subsidised meal is spread over the whole battalion, so a guest who pays cash puts his own
    /// share in the drawer and the rest is what the officers carry. `guestCost` returns zero for a
    /// subsidised meal, so that money never reached the drawer and the officers carried it a second
    /// time. Only a cash guest counts: a guest on his host, or one the mess paid for, changes nothing.
    static func guestCashShare(_ m: Meal) -> Double {
        guard m.sub, let g = m.guest, g.n > 0, g.mode == "c" else { return 0 }
        let units = Double(m.eaters.count) + Double(g.n)
        guard units > 0, m.total > 0 else { return 0 }
        return ((m.total / units) * Double(g.n) * 100).rounded() / 100
    }

    static func portions(_ m: Meal) -> Double { FinanceEngine.portions(m) }

    /// Food only.
    static func foodCost(_ m: Meal) -> Double { m.total }

    static func gasCost(_ m: Meal) -> Double { (m.gasCents ?? 0) / 100 }

    /// What the guests cost, split by who bears it.
    static func guestSplit(_ m: Meal) -> (cash: Double, free: Double, hosted: Double) {
        guard let g = m.guest, g.n > 0, !m.sub else { return (0, 0, 0) }
        let amount = guestCost(m)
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
        // the same figure the drawer and the book carry: at a subsidised meal `guestCost` is zero
        // and the guest's cash is his share, so the line read «0 جنيه بتدخل الخزنة» for money that
        // was in the drawer.
        let amount = FinanceEngine.guestCash(m)
        switch g.mode {
        case "f": return "ضيوف مش تابعين لحد: \(NumberText.plain(amount)) جنيه على الميس"
        case "c": return "ضيوف بيدفعوا كاش: \(NumberText.plain(amount)) جنيه بتدخل الخزنة"
        default: return "ضيوف على المضيف: \(NumberText.plain(amount)) جنيه على حسابه"
        }
    }

    static func rows(_ doc: BattalionData) -> [MealRow] { rows(doc.meals) }

    /// The same rows for any list of meals: the archive reads a closed month's meals through this,
    /// so a closed month and the open one are shown by one piece of arithmetic.
    static func rows(_ meals: [Meal]) -> [MealRow] {
        meals.map { m in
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
    /// (food and gas over portions, the same figure a head carries on a single meal's row).
    static func summary(_ doc: BattalionData) -> (count: Int, cost: Double, gas: Double,
                                                  portions: Double, average: Double) {
        let food = doc.meals.reduce(0.0) { $0 + foodCost($1) }
        let gas = doc.meals.reduce(0.0) { $0 + gasCost($1) }
        let portions = doc.meals.reduce(0.0) { $0 + Self.portions($1) }
        // what a head actually carries: the meal card adds the gas share to the food share (155 =
        // 125 + 30), so an average of food alone would disagree with every row under it
        let average = portions > 0 ? (food + gas) / portions : 0
        return (doc.meals.count, food, gas, portions, average)
    }

    /// «4 أنصبة» / «30 نصيب»: Arabic takes the plural from three to ten and the singular from eleven
    /// up, and the panel writes it that way on the row and in the hero caption.
    static func portionsText(_ n: Double) -> String {
        let rounded = n.rounded()
        if abs(rounded - n) < 0.001, rounded >= 3, rounded <= 10 {
            return Theme.number(n) + " أنصبة"
        }
        return Theme.number(n) + " نصيب"
    }

    /// The unit an item is measured in, from the store's own lines: the quiet line on a meal row
    /// says «رز ٤ كيلو», not «رز ٤». A piece stays «قطعة», and an item the store does not carry
    /// prints its figure with no unit rather than a made-up one.
    /// ١٦١-٤ — قرار طاهر: الصرف المجاني بيدخل التكلفة بصفر. الرز اللي اتشرى بفلوس قيمته محفوظة
    /// لحد ما يتاكل أو يهلك، والنقل للمطبخ ما بيضيّعش القيمة؛ وطاهر بيختار مصدر الوجبة بنفسه.
    /// فالسعر المكتوب على سطر صرف ما بيدخلش حساب الوجبة.
    static func lineCost(source: String, qty: Double, price: Double) -> Double {
        source == "i" ? 0 : qty * price
    }

    /// ١٦١ — سعر وحدة الصنف من المخزون (آخر سعر اتدفع فيه). صفر يعني مش معروف.
    static func unitCost(_ doc: BattalionData, item: String) -> Double {
        StockEngine.compute(doc).lines.first { $0.name == item }?.unitCost ?? 0
    }

    /// ١٦١ — وحدة الصنف زي ما هو في المخزون، عشان خانة الكمية تقول الكمية بأي.
    static func unit(_ doc: BattalionData, item: String) -> String {
        StockEngine.compute(doc).lines.first { $0.name == item }?.unit ?? unitsByItem(doc)[item] ?? ""
    }

    static func unitsByItem(_ doc: BattalionData) -> [String: String] {
        var out: [String: String] = [:]
        for line in StockEngine.compute(doc).lines where out[line.name] == nil {
            out[line.name] = line.unit
        }
        for buy in doc.buys where out[buy.item] == nil && !buy.unit.isEmpty {
            out[buy.item] = buy.unit
        }
        return out
    }

    /// The same line with the units in it, for the list row.
    static func ingredientsLine(_ m: Meal, units: [String: String]) -> String {
        guard !m.ings.isEmpty else { return "تكلفة جاهزة" }
        return m.ings.map { i in
            let qty = i.use ?? i.q ?? 0
            let unit = i.b == "c" ? " قطعة" : (units[i.n].map { " " + $0 } ?? "")
            return i.n + " " + NumberText.plain(qty) + unit
        }.joined(separator: " · ")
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
