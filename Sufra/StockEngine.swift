import Foundation

/// One line of the inventory screen.
struct StockLine: Identifiable {
    let id = UUID()
    let name: String
    let unit: String
    let qty: Double
    let ratio: Double
    let unitCost: Double

    var value: Double { max(0, qty) * unitCost }
    var pieces: Double? { ratio > 0 ? qty * ratio : nil }
    /// Short, not finished. An item drawn down to exactly nothing sits at zero and is simply
    /// used up; the tolerance is below zero, for rounding, so a zero line is never called short.
    var isNegative: Bool { qty < StockEngine.negativeThreshold }
}

/// One row that moved an item: what happened, when, and how much it added or took away.
struct StockMove: Identifiable {
    let id = UUID()
    let d: String
    let label: String
    let qty: Double
    let unit: String
    let note: String
}

struct StockResult {
    let lines: [StockLine]
    let totalValue: Double
}

/// Straight port of the web app's stock() (index.html): opening stock plus
/// purchases, minus usage from logged meals and waste, plus manual counts,
/// valued with the same oldest-first (FIFO) lot logic.
enum StockEngine {

    /// The one line between «zero, and used up» and «short». The store screen, the audit and the
    /// monitor used two different tolerances, so an item at -0.002 read as fine on one screen and as
    /// a red finding on another: one number, read by all three.
    static let negativeThreshold = -0.005

    private struct Lot {
        var d: String
        var i: Int
        var q: Double
        var c: Double
    }

    /// The store: what the shelves hold now. `totalValue` is the mess's goods both ways — this
    /// store plus the kitchen's — because the goods that went to the kitchen were paid for and are
    /// still the mess's until they are eaten or wasted. Reading the store alone dropped their value
    /// the day they were issued, and nothing on any screen said the mess had lost it.
    ///
    /// The store's own quantity already comes down by what was issued: recording an issue adds it to
    /// `used`, which this reads below. The kitchen's rows are the other half of that movement, not a
    /// second one.
    static func compute(_ data: BattalionData) -> StockResult {
        let store = storeLines(data)
        let kitchen = issuedLines(data, cost: store)
        return StockResult(lines: store.lines, totalValue: store.totalValue + kitchen.totalValue)
    }

    /// The store's own lines and value, with nothing of the kitchen's in them.
    static func storeLines(_ data: BattalionData) -> StockResult {
        var qty: [String: Double] = [:]
        var unit: [String: String] = [:]
        var ppu: [String: Double] = [:]
        var ratio: [String: Double] = [:]
        var lots: [String: [Lot]] = [:]
        var order: [String] = []
        var ix = 0

        func ensure(_ name: String, _ u: String) {
            if qty[name] == nil {
                qty[name] = 0
                unit[name] = u
                ppu[name] = 0
                ratio[name] = 0
                order.append(name)
            }
        }

        for o in data.opening where !o.n.isEmpty {
            ensure(o.n, o.u)
            // an opening row in another unit of the same family is read in the item's own unit:
            // 500 grams of rice on top of a kilo used to come out as 501
            let target = unit[o.n] ?? o.u
            let q = Units.convert(o.q, from: o.u, to: target) ?? o.q
            let uv: Double
            if let per = Units.convert(1, from: o.u, to: target), per > 0 { uv = o.uv / per } else { uv = o.uv }
            qty[o.n, default: 0] += q
            ppu[o.n] = uv
            lots[o.n, default: []].append(Lot(d: o.d, i: ix, q: q, c: uv))
            ix += 1
        }

        for b in data.buys where !b.item.isEmpty {
            if b.k == "m" || b.k == "gas" { continue }
            ensure(b.item, b.unit)
            let target = unit[b.item] ?? b.unit
            // a unit the app cannot size (a carton on an item kept in pieces) adds nothing here:
            // the same number in another unit is a made-up quantity, and the units check in المراقبة
            // names the purchase instead. The money still counts as spent.
            let q = Units.convert(b.qty, from: b.unit, to: target) ?? 0
            qty[b.item, default: 0] += q
            if q != 0 { ppu[b.item] = b.total / q }
            if let cnt = b.cnt, cnt > 0, q != 0 { ratio[b.item] = cnt / q }
            lots[b.item, default: []].append(Lot(d: b.d, i: ix, q: q, c: q != 0 ? b.total / q : 0))
            ix += 1
        }

        var used = data.used
        for m in data.meals {
            for ing in m.ings where ing.s != "i" {
                used[ing.n, default: 0] += (ing.use ?? ing.q ?? 0)
            }
        }
        for w in data.waste where w.src == "b" {
            used[w.item, default: 0] += w.qty
        }

        for k in order {
            qty[k] = (qty[k] ?? 0) - (used[k] ?? 0) + (data.adj[k] ?? 0)
        }

        for k in order {
            let sorted = (lots[k] ?? []).sorted { a, b in
                if a.d == b.d { return a.i < b.i }
                return a.d < b.d
            }
            let bought = sorted.reduce(0.0) { $0 + $1.q }
            let last = ppu[k] ?? 0
            var cons = bought - (qty[k] ?? 0)
            var remaining: [Lot] = []
            for var x in sorted {
                var q = x.q
                if cons > 0 {
                    let t = min(q, cons)
                    q -= t
                    cons -= t
                }
                if q > 1e-9 {
                    x.q = q
                    remaining.append(x)
                }
            }
            if cons < -1e-9 {
                remaining.append(Lot(d: "", i: ix, q: -cons, c: last))
                ix += 1
            }
            let val = remaining.reduce(0.0) { $0 + $1.q * $1.c }
            if (qty[k] ?? 0) > 1e-9 && val > 0 {
                ppu[k] = val / (qty[k] ?? 1)
            }
        }

        var lines: [StockLine] = []
        var total = 0.0
        for k in order {
            let line = StockLine(
                name: k,
                unit: unit[k] ?? "",
                qty: qty[k] ?? 0,
                ratio: ratio[k] ?? 0,
                unitCost: ppu[k] ?? 0
            )
            total += line.value
            lines.append(line)
        }
        return StockResult(lines: lines, totalValue: total)
    }

    /// Every row that moved one item, in date order, so a stock line can answer «ليه ناقص؟»
    /// without anyone rebuilding the sum by hand. Same rules as compute(): a buy is converted into
    /// the item's own unit, goods issued rather than taken from stock (`s == "i"`) are not stock,
    /// and only waste taken from stock counts. The rows add up to the line's qty.
    /// The kitchen's store, the web app's stockI(): what was issued to it (`iss`, less the incidental
    /// and gas rows), less what the meals marked as issued cooked, less what spoiled out of it, plus
    /// its own counts.
    ///
    /// Its value is the value of the goods that went into it: what they were worth on the shelf the
    /// day they left it. Those goods were paid for when they were bought, so eating them costs no
    /// new money — the value is already on the card, in the kitchen instead of on the shelf. A free
    /// issue (goods the store never carried, so it has no price for them) is worth nothing.
    static func computeIssued(_ data: BattalionData) -> StockResult {
        issuedLines(data, cost: storeLines(data))
    }

    private static func issuedLines(_ data: BattalionData, cost: StockResult) -> StockResult {
        var price: [String: Double] = [:]
        for line in cost.lines { price[line.name] = line.unitCost }
        var qty: [String: Double] = [:]
        var unit: [String: String] = [:]
        var ratio: [String: Double] = [:]
        var order: [String] = []

        func ensure(_ name: String, _ u: String) {
            if qty[name] == nil {
                qty[name] = 0
                unit[name] = u
                ratio[name] = 0
                order.append(name)
            }
        }

        for row in data.issues where !row.item.isEmpty && row.kind != "m" && row.kind != "gas" {
            ensure(row.item, row.unit)
            let target = unit[row.item] ?? row.unit
            let q = Units.convert(row.qty, from: row.unit, to: target) ?? 0
            qty[row.item, default: 0] += q
            if let cnt = row.cnt, cnt > 0, q != 0 { ratio[row.item] = cnt / q }
        }

        var used = data.usedI
        for m in data.meals {
            for ing in m.ings where ing.s == "i" {
                used[ing.n, default: 0] += (ing.use ?? ing.q ?? 0)
            }
        }
        for w in data.waste where w.src == "i" {
            used[w.item, default: 0] += w.qty
        }

        for k in order {
            qty[k] = (qty[k] ?? 0) - (used[k] ?? 0) + (data.adjI[k] ?? 0)
        }

        var lines: [StockLine] = []
        var total = 0.0
        for k in order {
            let line = StockLine(name: k, unit: unit[k] ?? "", qty: qty[k] ?? 0,
                                 ratio: ratio[k] ?? 0, unitCost: price[k] ?? 0)
            total += line.value
            lines.append(line)
        }
        return StockResult(lines: lines, totalValue: total)
    }

    static func movements(for name: String, in data: BattalionData) -> [StockMove] {
        var unit = ""
        for o in data.opening where o.n == name {
            unit = o.u
            break
        }
        if unit.isEmpty {
            for b in data.buys where b.item == name && b.k != "m" && b.k != "gas" {
                unit = b.unit
                break
            }
        }
        var out: [StockMove] = []
        for o in data.opening where o.n == name && o.q != 0 {
            out.append(StockMove(d: o.d, label: "أول المدة", qty: o.q, unit: o.u, note: ""))
        }
        for b in data.buys where b.item == name && b.k != "m" && b.k != "gas" {
            let q = Units.convert(b.qty, from: b.unit, to: unit) ?? 0
            if q != 0 {
                out.append(StockMove(d: b.d, label: "مشتريات", qty: q, unit: unit, note: b.who))
            }
        }
        for m in data.meals {
            for ing in m.ings where ing.n == name && ing.s != "i" {
                let q = ing.use ?? ing.q ?? 0
                if q != 0 {
                    out.append(StockMove(d: m.date, label: "وجبة", qty: -q, unit: unit, note: m.name))
                }
            }
        }
        for w in data.waste where w.item == name && w.src == "b" && w.qty != 0 {
            out.append(StockMove(d: "", label: "هالك", qty: -w.qty, unit: unit, note: ""))
        }
        if let u = data.used[name], u != 0 {
            out.append(StockMove(d: "", label: "صرف", qty: -u, unit: unit, note: ""))
        }
        if let a = data.adj[name], a != 0 {
            out.append(StockMove(d: "", label: "جرد", qty: a, unit: unit, note: ""))
        }
        return out.sorted { $0.d < $1.d }
    }

}

/// Unit handling, same table as the web app.
extension StockEngine {
    /// ٢٠٢ — سطر «بالقطعة» في ورقة الصنف كان بيختفي خالص لو الحقل فاضي، فالصف بيغيّر شكله من
    /// غير ما يقول ليه. بقى دايمًا موجود، واللي مش متسجل بيتقال.
    /// ١٦٢ — كل الأصناف اللي خلصت. شاشة المخزون كانت بتعرض أول واحد بس في «محتاج انتباه»
    /// والباقي بيختفي من القايمة (لأنه خلص) ومن الكارت (لأنه مش الأول) — يعني بيتمسح من الشاشة.
    static func finished(_ lines: [StockLine]) -> [StockLine] { lines.filter { $0.qty <= 0.005 } }

    static func piecesText(_ pieces: Double?) -> String {
        guard let pieces, pieces > 0 else { return "مش متسجل" }
        return NumberText.plain(pieces) + " قطعة"
    }
}

enum Units {
    /// The nine units a man can pick, in one place: the purchase line, the issue line and the
    /// sentence parser all read this list, so a unit added here is a unit everywhere and no screen
    /// can offer one the others do not know. شيكارة is his own word for a sack and belongs in it.
    static let all = ["كيلو", "جرام", "لتر", "قطعة", "علبة", "كرتونة", "كيس", "دستة", "شيكارة"]

    static func normalized(_ s: String) -> String {
        var t = String(String.UnicodeScalarView(
            s.unicodeScalars.filter { scalar in
                let v = scalar.value
                let isDiacritic = (0x064B...0x0652).contains(v) || v == 0x0640
                return !isDiacritic
            }
        ))
        t = t.replacingOccurrences(of: "أ", with: "ا")
        t = t.replacingOccurrences(of: "إ", with: "ا")
        t = t.replacingOccurrences(of: "آ", with: "ا")
        t = t.replacingOccurrences(of: "ة", with: "ه")
        t = t.replacingOccurrences(of: "ى", with: "ي")
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func info(_ u: String) -> (String, Double)? {
        switch normalized(u) {
        case "كيلو", "كجم", "كيلوجرام": return ("w", 1)
        case "جرام", "جم", "غرام": return ("w", 0.001)
        case "طن": return ("w", 1000)
        case "لتر": return ("v", 1)
        case "مل", "مللي": return ("v", 0.001)
        case "قطعه", "قطع", "حبه": return ("c", 1)
        case "دسته", "دزينه": return ("c", 12)
        default: return nil
        }
    }

    /// The value of `q` read in `to`'s unit, or nil when the two units are not the same family or
    /// either one is a unit the app cannot size (كيس، علبة، كرتونة، شيكارة).
    ///
    /// It used to hand the number back unchanged, so three cartons of eggs became three eggs in the
    /// store and a sack of rice became a kilo: a wrong figure written into the document that no
    /// screen called out.
    static func convert(_ q: Double, from: String, to: String) -> Double? {
        if normalized(from) == normalized(to) { return q }
        guard let a = info(from), let b = info(to), a.0 == b.0 else { return nil }
        return q * a.1 / b.1
    }
}
