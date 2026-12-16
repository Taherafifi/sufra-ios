import Foundation

/// The month close: the month is folded into the next period, the way the web app's
/// closeMonth (index.html:1761) folds it. Every man's balance becomes his opening balance,
/// the month's meals and payments are cleared, the stock and the incidentals that are left
/// carry into the new period, and the drawer figure becomes the opening cash.
///
/// One deliberate difference from the web. The web sets the carried balance (`ob`) to the
/// drawer cash. That is only right when the mess holds nothing but cash: it leaves the stock,
/// the incidentals, the gas, the custody and the men's unpaid balances with no counterpart on
/// the sources side, so a month closed that way shows a card that is short by their value and a
/// drawer audit out by the same amount. Here المرحّل is set to ليّا minus عليّا, the mess's own
/// money, which is what makes the two sides of the card agree and the audit read zero.
enum MonthCloseEngine {

    /// The document as it should be written for the new period.
    static func fold(_ raw: [String: Any], doc: BattalionData, today: String, label: String) -> [String: Any] {
        var out = raw
        let accounts = BalanceEngine.accounts(doc)
        let stock = StockEngine.compute(doc).totalValue
        let r = BalanceEngine.recon(doc, stockValue: stock)
        let cash = rd(FinanceEngine.cash(doc))
        // Each man's opening is written to the piastre, so المرحّل is worked out from the same
        // rounded figures: carrying a figure that disagrees with what was written would leave the
        // new month a piastre or two out on every man.
        let openings = accounts.rows.map { (id: $0.officerID, balance: rd($0.balance)) }
        let owedCarried = rd(openings.reduce(0.0) { $0 + $1.balance } + rd(BalanceEngine.departedOwed(doc)))
        let carried = rd(cash + r.stockValue + r.miscRemaining + r.gasRemaining
                         + r.custodyHeld + r.shortagesOwed + owedCarried - r.supplierDebt)

        // the month as it closed, kept the way the web keeps it
        var months = out["months"] as? [[String: Any]] ?? []
        months.append(monthRecord(doc, label: label))
        out["months"] = months

        // the month's meals are archived, and the stock they drew stays drawn after they are gone
        let meals = out["meals"] as? [[String: Any]] ?? []
        var arch = out["arch"] as? [[String: Any]] ?? []
        for var meal in meals {
            meal["per"] = doc.per
            arch.append(meal)
        }
        out["arch"] = arch

        var used = doc.used
        var usedI = (out["usedI"] as? [String: Any] ?? [:]).compactMapValues { $0 as? Double }
        for meal in doc.meals {
            for ing in meal.ings where !ing.n.isEmpty {
                let qty = ing.use ?? ing.q ?? 0
                if ing.s == "i" { usedI[ing.n, default: 0] += qty } else { used[ing.n, default: 0] += qty }
            }
        }
        out["used"] = used.mapValues { rd($0) }
        out["usedI"] = usedI.mapValues { rd($0) }

        // the incidentals that are left carry, with the count that says how much is left
        var mst: [String: Any] = [:]
        var mrem: [String: Any] = [:]
        for (key, row) in BalanceEngine.miscInventory(doc) where row.remaining > 1e-9 {
            mst[key] = ["src": key.hasPrefix("i|") ? "i" : "b",
                        "item": row.item,
                        "unit": row.unit,
                        "q": rd(row.remaining),
                        "v": rd(row.remainingValue)]
            mrem[key] = rd(row.remaining)
        }
        out["mst"] = mst
        out["mrem"] = mrem

        // each man's balance becomes his opening balance, dues included
        var open = out["open"] as? [String: Any] ?? [:]
        for row in openings { open[row.id] = row.balance }
        out["open"] = open
        out["odue"] = [[String: Any]]()

        // the fee money is inside the carried balance now, so it stops counting as this period's
        if var deps = out["deps"] as? [[String: Any]] {
            for i in deps.indices where isCash(deps[i]["cash"]) {
                deps[i]["folded"] = true
            }
            out["deps"] = deps
        }

        // the drawer, and the mess's own money carried into the new period
        out["cash0"] = cash
        out["ob"] = carried
        out["count"] = ""

        // the month itself is cleared
        out["meals"] = [[String: Any]]()
        out["pays"] = [[String: Any]]()
        out["misc"] = 0
        out["miscD"] = ""
        out["gas"] = 0
        out["gasD"] = ""
        out["per"] = doc.per + 1
        out["perStart"] = today
        out["locked"] = true
        out["wiz"] = [String: Any]()
        return out
    }

    static func monthRecord(_ doc: BattalionData, label: String) -> [String: Any] {
        let summary = MealEngine.summary(doc)
        let misc = BalanceEngine.miscUsed(doc)
        return [
            "id": "m" + String(UUID().uuidString.prefix(8)),
            "label": label,
            "per": doc.per,
            "meals": Double(summary.count),
            "total": rd(summary.cost),
            "average": rd(summary.average),
            "miscPerMeal": summary.count > 0 ? rd(misc / Double(summary.count)) : 0,
            "approved": false,
            "closedAt": Date().timeIntervalSince1970 * 1000
        ]
    }

    private static func isCash(_ v: Any?) -> Bool {
        if let b = v as? Bool { return b }
        if let n = v as? Int { return n == 1 }
        if let n = v as? Double { return n == 1 }
        return false
    }

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }
}
