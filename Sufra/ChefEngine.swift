import Foundation

/// اقتراح: what the kitchen can cook out of what is actually in the store, for how many men,
/// for how many days, and what is one ingredient short.
///
/// A port of the web app's chef (its nz, CAN, REC, pools, maxS, miss, cook and mkPlan): names
/// are folded to a canonical ingredient, quantities are converted to one base unit per
/// ingredient, a recipe asks for so much of its core items per man, and the plan picks the
/// dish that best fits the store without repeating one within three days.
enum ChefEngine {

    // MARK: - names

    /// Folds the Arabic a man actually types: no diacritics, alef in any form, ة as ه, ى as ي.
    static func normalize(_ s: String) -> String {
        var out = ""
        for scalar in s.unicodeScalars {
            let v = scalar.value
            if (0x064B...0x0652).contains(v) || v == 0x0640 { continue }
            switch scalar {
            case "أ", "إ", "آ": out.append("ا")
            case "ة": out.append("ه")
            case "ى": out.append("ي")
            default: out.append(Character(scalar))
            }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }

    struct Ingredient {
        let key: String
        let name: String
        let aliases: [String]
        /// how many kilos one piece weighs, when the store counts it in pieces
        let pieceWeight: Double?
        let counted: Bool
    }

    /// The names the store's items are read by. A name matches when the whole folded name is one
    /// of these, so each ingredient carries every word a man writes for it and no stems: «بطاط»
    /// alone used to catch anything with those letters in it.
    static let ingredients: [Ingredient] = [
        Ingredient(key: "chicken", name: "فراخ", aliases: ["فراخ", "دجاج", "فرخ", "فرخة", "دجاجة"], pieceWeight: 0.3, counted: false),
        Ingredient(key: "meat", name: "لحمة", aliases: ["لحم", "لحمة", "كفتة", "مفروم", "كندوز", "ضاني", "بتلو"], pieceWeight: 0.25, counted: false),
        Ingredient(key: "fish", name: "سمك", aliases: ["سمك", "بلطي", "بوري"], pieceWeight: 0.35, counted: false),
        Ingredient(key: "rice", name: "رز", aliases: ["رز", "ارز"], pieceWeight: nil, counted: false),
        Ingredient(key: "pasta", name: "مكرونة", aliases: ["مكرونة", "معكرونة", "سباجتي", "شعري"], pieceWeight: nil, counted: false),
        Ingredient(key: "lentil", name: "عدس", aliases: ["عدس"], pieceWeight: nil, counted: false),
        Ingredient(key: "fava", name: "فول", aliases: ["فول"], pieceWeight: nil, counted: false),
        Ingredient(key: "potato", name: "بطاطس", aliases: ["بطاطس", "بطاطا"], pieceWeight: 0.15, counted: false),
        Ingredient(key: "tomato", name: "طماطم", aliases: ["طماطم", "قوطة"], pieceWeight: 0.1, counted: false),
        Ingredient(key: "onion", name: "بصل", aliases: ["بصل"], pieceWeight: 0.15, counted: false),
        Ingredient(key: "okra", name: "بامية", aliases: ["بامية"], pieceWeight: 0.01, counted: false),
        Ingredient(key: "mol", name: "ملوخية", aliases: ["ملوخية"], pieceWeight: nil, counted: false),
        Ingredient(key: "peas", name: "بسلة", aliases: ["بسلة"], pieceWeight: nil, counted: false),
        Ingredient(key: "zucc", name: "كوسة", aliases: ["كوسة"], pieceWeight: 0.12, counted: false),
        Ingredient(key: "eggp", name: "باذنجان", aliases: ["باذنجان", "بتنجان"], pieceWeight: 0.25, counted: false),
        Ingredient(key: "carrot", name: "جزر", aliases: ["جزر"], pieceWeight: 0.1, counted: false),
        Ingredient(key: "eggs", name: "بيض", aliases: ["بيض", "بيضة"], pieceWeight: nil, counted: true),
        Ingredient(key: "bread", name: "عيش", aliases: ["عيش", "خبز"], pieceWeight: nil, counted: true),
        Ingredient(key: "oil", name: "زيت", aliases: ["زيت", "سمن", "سمنة"], pieceWeight: nil, counted: false),
        Ingredient(key: "cheese", name: "جبنة", aliases: ["جبن"], pieceWeight: nil, counted: false)
    ]

    private static let byKey: [String: Ingredient] = Dictionary(uniqueKeysWithValues: ingredients.map { ($0.key, $0) })

    static func ingredient(_ key: String) -> Ingredient? { byKey[key] }

    /// Which ingredient a typed name means, or nil when the store holds something the chef does
    /// not know how to cook with.
    ///
    /// The whole name has to be one of the ingredient's own names. Matching on "contains" read
    /// زيتون as زيت and فول سوداني as فول, so the plan cooked a dish out of something that was not
    /// on the shelf. «ال» in front of the name is the only thing dropped.
    static func canon(_ name: String) -> String? {
        let folded = normalize(name)
        let bare = folded.hasPrefix("ال") ? String(folded.dropFirst(2)) : folded
        for item in ingredients where item.aliases.contains(where: {
            let alias = normalize($0)
            return alias == folded || alias == bare
        }) {
            return item.key
        }
        return nil
    }

    // MARK: - recipes

    struct Recipe {
        let name: String
        /// b = breakfast, l = lunch, d = dinner
        let types: [String]
        /// the ingredients the dish cannot be made without, per man
        let core: [(key: String, amount: Double)]
        /// what it would like, taken only as far as the store allows
        let optional: [(key: String, amount: Double)]
    }

    static let recipes: [Recipe] = [
        Recipe(name: "فول بالزيت والبصل", types: ["b"], core: [("fava", 0.08)],
               optional: [("oil", 0.01), ("onion", 0.02), ("bread", 2)]),
        Recipe(name: "بيض مقلي أو مسلوق مع عيش", types: ["b"], core: [("eggs", 2)],
               optional: [("bread", 2), ("cheese", 0.02)]),
        Recipe(name: "شكشوكة", types: ["b", "d"], core: [("eggs", 2), ("tomato", 0.1)],
               optional: [("onion", 0.03), ("oil", 0.01), ("bread", 2)]),
        Recipe(name: "بطاطس محمّرة", types: ["b", "d"], core: [("potato", 0.2), ("oil", 0.03)],
               optional: [("bread", 2)]),
        Recipe(name: "فراخ مشوية مع رز", types: ["l", "d"], core: [("chicken", 0.3), ("rice", 0.1)],
               optional: [("onion", 0.03), ("oil", 0.015)]),
        Recipe(name: "ملوخية بالفراخ", types: ["l", "d"], core: [("mol", 0.1), ("chicken", 0.3)],
               optional: [("rice", 0.1), ("onion", 0.03)]),
        Recipe(name: "بامية باللحمة", types: ["l", "d"], core: [("okra", 0.2), ("meat", 0.1)],
               optional: [("tomato", 0.05), ("rice", 0.1), ("onion", 0.03)]),
        Recipe(name: "بسلة باللحمة", types: ["l", "d"], core: [("peas", 0.15), ("meat", 0.1)],
               optional: [("tomato", 0.05), ("rice", 0.1), ("carrot", 0.05)]),
        Recipe(name: "مكرونة بالصلصة", types: ["l", "d"], core: [("pasta", 0.1), ("tomato", 0.15)],
               optional: [("onion", 0.03), ("oil", 0.01)]),
        Recipe(name: "مكرونة باللحمة المفرومة", types: ["l", "d"],
               core: [("pasta", 0.1), ("meat", 0.08), ("tomato", 0.1)],
               optional: [("onion", 0.03)]),
        Recipe(name: "كشري", types: ["l", "d"],
               core: [("rice", 0.07), ("pasta", 0.04), ("lentil", 0.03)],
               optional: [("onion", 0.05), ("tomato", 0.1)]),
        Recipe(name: "بطاطس بالفراخ في الفرن", types: ["l", "d"],
               core: [("potato", 0.2), ("chicken", 0.3)], optional: [("onion", 0.03)]),
        Recipe(name: "سمك مقلي مع رز", types: ["l", "d"], core: [("fish", 0.25), ("rice", 0.1)],
               optional: [("oil", 0.03)]),
        Recipe(name: "شوربة عدس", types: ["d", "l"], core: [("lentil", 0.07)],
               optional: [("onion", 0.03), ("carrot", 0.03), ("bread", 2)]),
        Recipe(name: "كفتة مع رز", types: ["l", "d"], core: [("meat", 0.15), ("rice", 0.1)],
               optional: [("onion", 0.03)]),
        Recipe(name: "كوسة محشية", types: ["l"], core: [("zucc", 0.25), ("rice", 0.05)],
               optional: [("tomato", 0.05)]),
        Recipe(name: "مسقعة", types: ["l", "d"], core: [("eggp", 0.25), ("tomato", 0.1)],
               optional: [("oil", 0.03), ("bread", 2)])
    ]

    // MARK: - units

    /// One base unit per ingredient: kilos, litres, or pieces for eggs and bread.
    ///
    /// nil when the store's own unit is one the chef cannot size. It used to fall back to half a
    /// kilo for anything it did not recognise, so five sacks of rice read as two and a half kilos
    /// and the plan said the store was short while it was full. A unit it cannot read is named in
    /// `Store.unknown` now instead of being guessed at.
    static func toBase(_ key: String, unit: String, qty: Double, ratio: Double) -> Double? {
        guard let item = ingredient(key) else { return nil }
        let u = normalize(unit)
        if item.counted {
            if u == "دسته" { return qty * 12 }
            // a carton of eggs is only a number of eggs when the store says how many: 30 was a
            // guess, and a guess here turns one carton into a different number of eggs
            if u == "كرتونه" || u == "طبق" { return ratio > 0 ? qty * ratio : nil }
            if u == "قطعه" || u == "قطع" || u == "حبه" || u == "بيضه" { return qty }
            return nil
        }
        if u == "كيلو" || u == "كجم" || u == "كيلوجرام" || u == "لتر" { return qty }
        if u == "جرام" || u == "جم" || u == "غرام" { return qty / 1000 }
        if u == "مل" || u == "مللي" { return qty / 1000 }
        // pieces of a weighed ingredient: only when the store says what one piece weighs
        if ratio > 0, let pw = item.pieceWeight { return qty * ratio * pw }
        return nil
    }

    /// How a quantity reads in the store's own language.
    static func amountText(_ key: String, _ value: Double) -> String {
        if ingredient(key)?.counted == true { return NumberText.plain((value - 1e-9).rounded(.up)) + " قطعة" }
        if value < 1 { return NumberText.plain(((value * 1000) - 1e-9).rounded(.up)) + " جرام" }
        return NumberText.plain((value * 100).rounded() / 100) + " كيلو"
    }

    // MARK: - the store as the chef sees it

    struct Pool {
        var free: Double
        var paid: Double
        var unitCost: Double
    }

    struct Store {
        var pools: [String: Pool]
        var unknown: [String]
        var order: [String]

        func available(_ key: String) -> Double {
            guard let pool = pools[key] else { return 0 }
            return pool.free + pool.paid
        }
    }

    static func store(_ doc: BattalionData) -> Store {
        var pools: [String: Pool] = [:]
        var valued: [String: Double] = [:]
        var valuedQty: [String: Double] = [:]
        var unknown: [String] = []
        var order: [String] = []
        for line in StockEngine.compute(doc).lines where line.qty > 1e-6 {
            guard let key = canon(line.name) else {
                if !unknown.contains(line.name) { unknown.append(line.name) }
                continue
            }
            guard let base = toBase(key, unit: line.unit, qty: line.qty, ratio: line.ratio) else {
                // the chef cannot size this unit, so the line is named rather than guessed at
                if !unknown.contains(line.name) { unknown.append(line.name) }
                continue
            }
            if pools[key] == nil {
                pools[key] = Pool(free: 0, paid: 0, unitCost: 0)
                order.append(key)
            }
            pools[key]?.paid += base
            let perUnit = toBase(key, unit: line.unit, qty: 1, ratio: line.ratio) ?? 0
            if perUnit > 0, line.unitCost > 0 {
                valued[key, default: 0] += base * (line.unitCost / perUnit)
                valuedQty[key, default: 0] += base
            }
        }
        // the kitchen's shelf is free to cook from: those goods were paid for when they were bought,
        // so a meal made from them costs no money. Without this pool every meal was priced as if its
        // ingredients had to be bought again, which is what made the suggestion's cost too high.
        for line in StockEngine.computeIssued(doc).lines where line.qty > 1e-6 {
            guard let key = canon(line.name),
                  let base = toBase(key, unit: line.unit, qty: line.qty, ratio: line.ratio) else {
                if !unknown.contains(line.name) { unknown.append(line.name) }
                continue
            }
            if pools[key] == nil {
                pools[key] = Pool(free: 0, paid: 0, unitCost: 0)
                order.append(key)
            }
            pools[key]?.free += base
        }
        // one ingredient can sit in the store on more than one line (فراخ and دجاج, two prices):
        // its cost is the weighted average of what is actually there, not whichever line came last
        for key in order {
            if let q = valuedQty[key], q > 1e-9, let value = valued[key] {
                pools[key]?.unitCost = value / q
            }
        }
        return Store(pools: pools, unknown: unknown, order: order)
    }

    /// How many men a dish can feed from this store.
    static func servings(_ recipe: Recipe, _ store: Store) -> Int {
        var least = Int.max
        for item in recipe.core {
            let canMake = Int(floor(store.available(item.key) / item.amount + 1e-9))
            least = min(least, canMake)
        }
        return least == Int.max ? 0 : max(0, least)
    }

    /// What a dish is short of, for this many men.
    static func missing(_ recipe: Recipe, _ store: Store, people: Int) -> [String] {
        recipe.core.compactMap { item in
            let need = item.amount * Double(people)
            let have = store.available(item.key)
            guard have < need - 1e-9 else { return nil }
            let name = ingredient(item.key)?.name ?? item.key
            return name + " (ناقص " + amountText(item.key, need - have) + ")"
        }
    }

    /// Cooking it takes from the store: the free goods first, and only what has to be bought
    /// costs money.
    static func cook(_ recipe: Recipe, _ store: inout Store, people: Int) -> (cost: Double, used: [String]) {
        var cost = 0.0
        var used: [String] = []
        let all = recipe.core.map { ($0.key, $0.amount, true) } + recipe.optional.map { ($0.key, $0.amount, false) }
        for (key, amount, isCore) in all {
            let need = amount * Double(people)
            let take = isCore ? need : min(need, store.available(key))
            guard take > 1e-9, var pool = store.pools[key] else { continue }
            let fromFree = min(pool.free, take)
            pool.free -= fromFree
            let rest = take - fromFree
            var paidTaken = 0.0
            if rest > 0 {
                paidTaken = min(pool.paid, rest)
                pool.paid -= paidTaken
                cost += paidTaken * pool.unitCost
            }
            store.pools[key] = pool
            used.append((ingredient(key)?.name ?? key) + " " + amountText(key, take))
        }
        return ((cost * 100).rounded() / 100, used)
    }

    // MARK: - the plan

    struct Slot {
        let date: String
        let type: String
        let recipe: Recipe?
        let cost: Double
        let used: [String]
    }

    static func typeLabel(_ t: String) -> String {
        t == "b" ? "فطار" : t == "l" ? "غداء" : "عشاء"
    }

    static func addDays(_ date: String, _ days: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let base = formatter.date(from: date) else { return date }
        let next = Calendar.current.date(byAdding: .day, value: days, to: base) ?? base
        return formatter.string(from: next)
    }

    /// The plan: for each day and each meal the kitchen serves, the dish that fits the store
    /// best, with a dish not repeated inside three days while anything else will do.
    static func plan(people: Int, days: Int, types: [String], start: String,
                     store: Store) -> (slots: [Slot], left: Store) {
        // مفيش ناس، مفيش خطة. صفر كان بيعدّي: `servings >= people` صح دايمًا، والقسمة على
        // `amount * people` بتطلع inf، فبتطلع خطة كاملة لواحد مش موجود.
        guard people > 0 else { return ([], store) }
        var working = store
        var slots: [Slot] = []
        var lastDay: [String: Int] = [:]
        for day in 0..<max(1, days) {
            let date = addDays(start, day)
            for type in types {
                var best: Recipe?
                var bestScore = -Double.greatestFiniteMagnitude
                for recipe in recipes where recipe.types.contains(type) {
                    guard servings(recipe, working) >= people else { continue }
                    let repeats = lastDay[recipe.name].map { day - $0 < 3 } ?? false
                    var tightest = Double.greatestFiniteMagnitude
                    for item in recipe.core {
                        tightest = min(tightest, working.available(item.key) / (item.amount * Double(people)))
                    }
                    let score = Double(recipe.core.count) * 10 + tightest - (repeats ? 40 : 0)
                    if score > bestScore {
                        bestScore = score
                        best = recipe
                    }
                }
                guard let dish = best else {
                    slots.append(Slot(date: date, type: type, recipe: nil, cost: 0, used: []))
                    continue
                }
                let cooked = cook(dish, &working, people: people)
                lastDay[dish.name] = day
                slots.append(Slot(date: date, type: type, recipe: dish, cost: cooked.cost, used: cooked.used))
            }
        }
        return (slots, working)
    }
}
