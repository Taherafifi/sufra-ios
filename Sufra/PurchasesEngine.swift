import Foundation

/// One price paid for an item, converted to the item's own unit.
struct PricePoint {
    let d: String
    let who: String
    let unitPrice: Double
}

/// Port of the web app's vp(): per item, the last / lowest / highest / average
/// price and the cheapest supplier by that supplier's own average.
struct PriceRow {
    let item: String
    let unit: String
    let last: Double
    let min: Double
    let max: Double
    let avg: Double
    let cheapestWho: String
    let cheapestPrice: Double
    let points: [PricePoint]
    /// Purchases of the same item in a unit that does not convert into `unit`, so they are not in
    /// last/min/max/avg. The figures above are a part of the item's history, and the row has to say
    /// so instead of reading as the whole of it.
    let skipped: Int
}

struct BuyDay {
    let d: String
    let rows: [Buy]
    let total: Double
}

enum PurchasesEngine {

    static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    static func canConvert(_ from: String, _ to: String) -> Bool {
        if Units.normalized(from) == Units.normalized(to) { return true }
        guard let a = Units.info(from), let b = Units.info(to) else { return false }
        return a.0 == b.0
    }

    /// Purchases grouped by day, newest day first, rows in the order they were recorded.
    static func dayGroups(_ doc: BattalionData) -> [BuyDay] {
        var order: [String] = []
        var byDay: [String: [Buy]] = [:]
        for b in doc.buys {
            if byDay[b.d] == nil { order.append(b.d) }
            byDay[b.d, default: []].append(b)
        }
        let days = order.sorted { $0 > $1 }
        return days.map { d in
            let rows = byDay[d] ?? []
            return BuyDay(d: d, rows: rows, total: rd(rows.reduce(0.0) { $0 + $1.total }))
        }
    }

    static func priceHistory(_ doc: BattalionData) -> [PriceRow] {
        var order: [String] = []
        var groups: [String: [Buy]] = [:]
        for b in doc.buys where !b.item.isEmpty {
            if groups[b.item] == nil { order.append(b.item) }
            groups[b.item, default: []].append(b)
        }

        var out: [PriceRow] = []
        for item in order.sorted() {
            let rows = groups[item] ?? []
            guard let base = rows.first?.unit else { continue }
            let skipped = rows.filter { $0.qty > 0 && !canConvert($0.unit, base) }.count
            let points: [PricePoint] = rows
                .filter { canConvert($0.unit, base) && $0.qty > 0 }
                .map { b in
                    let q = Units.convert(b.qty, from: b.unit, to: base) ?? 0
                    return PricePoint(d: b.d, who: b.who, unitPrice: q > 0 ? b.total / q : 0)
                }
                .sorted { $0.d < $1.d }
            guard !points.isEmpty else { continue }
            let prices = points.map { $0.unitPrice }
            let sum = prices.reduce(0.0, +)

            var supplierSum: [String: Double] = [:]
            var supplierCount: [String: Double] = [:]
            for p in points {
                let who = p.who.isEmpty ? "نقدي" : p.who
                supplierSum[who, default: 0] += p.unitPrice
                supplierCount[who, default: 0] += 1
            }
            let averages = supplierSum.map { ($0.key, $0.value / (supplierCount[$0.key] ?? 1)) }
            // two suppliers at the same average used to flip between builds: the dictionary has no
            // order, so the name breaks the tie and the answer is the same every time
            let cheapest = averages.min { ($0.1, $0.0) < ($1.1, $1.0) }

            out.append(PriceRow(item: item,
                                unit: base,
                                last: prices.last ?? 0,
                                min: prices.min() ?? 0,
                                max: prices.max() ?? 0,
                                avg: sum / Double(prices.count),
                                cheapestWho: cheapest?.0 ?? "",
                                cheapestPrice: cheapest?.1 ?? 0,
                                points: points,
                                skipped: skipped))
        }
        return out
    }

    /// Suppliers already used, most recent first, for the form's picker.
    static func suppliers(_ doc: BattalionData) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for b in doc.buys.reversed() where !b.who.isEmpty {
            if seen.insert(b.who).inserted { out.append(b.who) }
        }
        for d in doc.supplierDebts where !d.who.isEmpty {
            if seen.insert(d.who).inserted { out.append(d.who) }
        }
        return out
    }

    /// Custody holders money can be paid from.
    static func custodyNames(_ doc: BattalionData) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for c in doc.custodies where !c.who.isEmpty {
            if seen.insert(c.who).inserted { out.append(c.who) }
        }
        return out
    }

    /// What a purchase actually takes out of the drawer, the same way the web
    /// app's cash() counts it: the paid part, and only when no custody paid it.
    static func drawerOut(_ b: Buy) -> Double {
        guard b.cu.isEmpty, b.paid > 0 else { return 0 }
        return b.paid
    }

    static func label(_ b: Buy) -> String {
        switch b.k {
        case "m": return "نثريات"
        case "mm": return "نثريات على الوجبة"
        case "gas": return "أنبوبة غاز"
        default: return "أكل"
        }
    }
}

extension Buy: Identifiable {}
