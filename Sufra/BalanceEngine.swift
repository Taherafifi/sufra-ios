import Foundation

/// One officer's account for the period.
struct AccountRow {
    let officerID: String
    let name: String
    let own: Double
    let meals: Double
    let gas: Double
    let nc: Double
    let share: Double
    let opening: Double
    let paid: Double
    let total: Double
    /// What he consumed, less what he paid.
    let balance: Double
    /// What he paid of his أساسي, from the deposit rows — the same figure الضباط and التصفية use.
    let feePaid: Double
    /// What the mess paid him back when his settle was paid: the other half of the same account, so
    /// the columns reach the total instead of stopping short by it.
    let takenBack: Double
    /// What is standing between him and the mess: his balance less the أساسي he paid, and nothing
    /// at all once a settle was paid and closed his account. الضباط، الحساب and التصفية print this
    /// one figure for one man — it is worked out here and nowhere else.
    let standing: Double
}

/// A sheet presents one officer's row, so the row carries its own identity.
extension AccountRow: Identifiable {
    var id: String { officerID }

    /// His share of the incidentals and of the waste that was distributed, without his gas.
    /// The screens print this and his gas side by side: the one figure that used to be
    /// labelled «نثرياته» carried both, which read as a contradiction of its own note.
    var incidentals: Double { nc - gas }
}

struct Accounts {
    let count: Double
    let subsTotal: Double
    let indirectTotal: Double
    let portions: Double
    let rate: Double
    let share: Double
    let rows: [AccountRow]
}

struct BalanceLine {
    let label: String
    let value: Double
}

struct BalanceSides {
    let assets: [BalanceLine]
    let sources: [BalanceLine]
    let assetsTotal: Double
    let sourcesTotal: Double
    let gap: Double
    let counted: Bool
}

/// التقفيل as one card, in the order his own screen reads it: what was collected into the
/// drawer, then what the mess holds (ليّا), then what it owes (عليّا), then the difference
/// between the two, which is the mess's own money, and finally whether that difference is
/// the same as what came in plus what last month carried.
struct ClosingCard {
    /// أساسي الميس المدفوع فعلاً: the deposits that actually reached the drawer and are still
    /// standing. A settle that was paid discharges it, so it stops counting here — the cash it
    /// turned into has already left the drawer by then, and a source that outlived its money is
    /// what opened the card's gap by the whole fee.
    let collected: Double
    let liyya: [BalanceLine]
    let liyyaTotal: Double
    let aleyya: [BalanceLine]
    let aleyyaTotal: Double
    /// فلوس الميس = ليّا − عليّا
    let mess: Double
    /// المرحّل من الشهر اللي فات: money the mess already had before this month
    let carried: Double
    /// هالك على الميس: stock the mess paid for, lost, and nobody carries
    let wasteLoss: Double
    /// ضيوف على الميس: guests the mess fed and nobody pays for
    let freeGuests: Double
    /// هالك موزّع على الوجبات: charged to the officers, so it sits inside what they owe
    let wasteDistributed: Double
    /// كل واحد وعهدته: positive is money in his hand, negative is money the mess owes him.
    /// The same figures the audit names, so the screen and the audit cannot disagree.
    let custody: [BalanceLine]
    /// أساسي الميس + المرحّل − هالك − ضيوف, the other way of saying فلوس الميس
    let mineTotal: Double

    var difference: Double { ((mess - mineTotal) * 100).rounded() / 100 }
    /// the check line passes when the two reckonings agree to the pound
    var balances: Bool { abs(difference) < 0.5 }
}

struct Recon {
    let stockValue: Double
    let miscRemaining: Double
    let gasRemaining: Double
    /// Net, and the figure the cash equation uses: a man in credit reduces what the officers owe.
    let owed: Double
    /// The same men, split for the screen that prints them: what they owe, and what is owed to
    /// them. The label says what they owe, so it carries the gross figure and the credit is its
    /// own line — the two still add up to `owed`, so the column keeps balancing.
    let owedGross: Double
    let owedCredit: Double
    /// The men on the roll alone, before anything is deducted: what each owes at his balance, with no
    /// أساسي taken off and nobody who has left mixed in. The card prints this one and names it,
    /// because the fee it does not deduct is standing on the sources side of the same card.
    let officerOwedGross: Double
    /// What is owed to the men on the roll: the credit side of the same column.
    let officerOwedCredit: Double

    /// What is owed to the suppliers, gross: the figure the sources side names as their money.
    let supplierDebt: Double
    /// The other side of that same column: a supplier the mess has paid more than it owed him.
    /// It is negative by construction, and it is the mess's money going out, so it reduces the
    /// sources side exactly as the debt adds to it.
    let supplierCredit: Double
    let depositsInDrawer: Double
    let carried: Double
    let wasteLoss: Double
    let freeGuests: Double
    let custodyHeld: Double
    let shortagesOwed: Double
    let expectedCash: Double
    /// What the books say the drawer should hold, worked out the other way round.
    let expectedObligations: Double
    /// Gap between the two independent reckonings of the drawer.
    let systemDiff: Double
}

/// Port of the web app's acc(), debts(), recon() and closingSides().
enum BalanceEngine {

    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    // MARK: indirect costs (النثريات)

    struct MiscRow {
        let item: String
        let unit: String
        let available: Double
        let availableValue: Double
        let remaining: Double
        let remainingValue: Double
        let usedValue: Double
    }

    /// One incidentals item as a screen needs it: what was available, what is left, and
    /// what it cost. Sorted by name so the list does not jump about between reads.
    struct MiscItem: Identifiable {
        let key: String
        let item: String
        let unit: String
        let available: Double
        let availableValue: Double
        let remaining: Double
        let remainingValue: Double
        let usedValue: Double
        var id: String { key }
    }

    static func miscRows(_ doc: BattalionData) -> [MiscItem] {
        miscInventory(doc)
            .map { key, row in
                MiscItem(key: key, item: row.item, unit: row.unit,
                         available: row.available, availableValue: row.availableValue,
                         remaining: row.remaining, remainingValue: row.remainingValue,
                         usedValue: row.usedValue)
            }
            .sorted { $0.item < $1.item }
    }

    static func miscInventory(_ doc: BattalionData) -> [String: MiscRow] {
        struct Build {
            var item = ""
            var open = 0.0
            var openValue = 0.0
            var boughtQty = 0.0
            var boughtValue = 0.0
            var unit = ""
        }
        var rows: [String: Build] = [:]

        for (key, item) in doc.miscStock {
            var r = rows[key] ?? Build()
            r.item = item.item
            r.open = item.qty
            r.openValue = item.value
            if !item.unit.isEmpty { r.unit = item.unit }
            rows[key] = r
        }

        for b in doc.buys where b.k == "m" && b.per == doc.per {
            let key = "b|" + b.item
            var r = rows[key] ?? Build()
            if r.item.isEmpty { r.item = b.item }
            if r.unit.isEmpty { r.unit = b.unit }
            r.boughtQty += Units.convert(b.qty, from: b.unit, to: r.unit) ?? 0
            r.boughtValue += b.total
            rows[key] = r
        }

        for i in doc.issues where i.kind == "m" && i.per == doc.per {
            let key = "i|" + i.item
            var r = rows[key] ?? Build()
            if r.item.isEmpty { r.item = i.item }
            if r.unit.isEmpty { r.unit = i.unit }
            r.boughtQty += Units.convert(i.qty, from: i.unit, to: r.unit) ?? 0
            rows[key] = r
        }

        var out: [String: MiscRow] = [:]
        for (k, r) in rows {
            let available = r.open + r.boughtQty
            let avg = available > 0 ? (r.openValue + r.boughtValue) / available : 0
            let stored = doc.miscRemaining[k]
            let remaining = stored == nil ? 0 : min(max(0, stored ?? 0), available)
            out[k] = MiscRow(item: r.item.isEmpty ? k : r.item,
                             unit: r.unit,
                             available: available,
                             availableValue: available * avg,
                             remaining: remaining,
                             remainingValue: remaining * avg,
                             usedValue: (available - remaining) * avg)
        }
        return out
    }

    static func miscUsed(_ doc: BattalionData) -> Double {
        miscInventory(doc).values.reduce(0.0) { $0 + $1.usedValue }
    }

    /// Half a pound is the slack on a count, the same threshold «مسدّد» uses on an account: under
    /// it the drawer is taken as agreed. One figure, so the screen and the close cannot disagree
    /// about whether a count needs allocating.
    static let countSlack: Double = 0.5

    /// The period's incidentals: what was actually bought and used. There is no hand-typed figure in
    /// this any more — the settings screen asked for one, and a number nothing works out is not a cost
    /// the books can explain.
    static func miscTotal(_ doc: BattalionData) -> Double { miscUsed(doc) }

    static func wasteDistributed(_ doc: BattalionData) -> Double {
        doc.waste.filter { $0.mode == "d" && $0.per == doc.per }.reduce(0.0) { $0 + $1.value }
    }

    /// Waste the mess bore. It follows the period, the way the distributed waste already does:
    /// a loss booked last month was carried in the figure the last close handed over, and
    /// counting it again would take it off the new month's card a second time.
    static func wasteLoss(_ doc: BattalionData) -> Double {
        doc.waste.filter { $0.mode == "l" && $0.per == doc.per }.reduce(0.0) { $0 + $1.value }
    }

    static func gasShare(_ m: Meal, _ id: String) -> Double {
        ((m.gasShares.first { $0.id == id }?.cents) ?? 0) / 100
    }

    static func gasBalance(_ doc: BattalionData) -> Double {
        let cylinders = doc.gasCylinders.reduce(0.0) { $0 + ($1.closed ? 0 : $1.remainingCents / 100) }
        let old = doc.oldGas.reduce(0.0) { $0 + $1.qty * $1.unitValue }
        return rd(cylinders + old)
    }

    // MARK: custody and shortages

    /// The id a new row writes next to the name: the officer's, when exactly one man on the roll
    /// carries that name. A shared or unknown name writes nothing rather than a guess — the same rule
    /// the readers refuse on (item 13, decision 44).
    static func officerID(for name: String, in doc: BattalionData) -> String {
        let matches = doc.officers.filter { $0.name == name }
        return matches.count == 1 ? matches[0].id : ""
    }

    /// A row belongs to the man when it names his id or his name: rows written since the link exists
    /// carry `oid`, rows written before it carry only the name, and a man who renames himself keeps
    /// the money either way (item 13). `key` is an officer id for a man on the roll, or a name for
    /// anyone else.
    static func custodyBalance(_ doc: BattalionData, _ key: String, alsoName name: String = "") -> Double {
        func either(_ value: String) -> Bool { value == key || (!name.isEmpty && value == name) }
        func his(_ rowOfficer: String, _ rowName: String) -> Bool {
            if !rowOfficer.isEmpty && either(rowOfficer) { return true }
            return either(rowName)
        }
        let mine = doc.custodies.filter { his($0.officer, $0.who) }
        let adv = mine.filter { $0.kind == "adv" }.reduce(0.0) { $0 + $1.amount }
        let ret = mine.filter { $0.kind == "ret" }.reduce(0.0) { $0 + $1.amount }
        let spent = doc.buys.filter { either($0.cu) }.reduce(0.0) { $0 + $1.paid }
        let trOut = mine.filter { $0.kind == "tr" }.reduce(0.0) { $0 + $1.amount }
        let trIn = doc.custodies
            .filter { $0.kind == "tr" && (either($0.to) || (!($0.officer.isEmpty) && either($0.officer))) }
            .reduce(0.0) { $0 + $1.amount }
        let written = mine.filter { $0.kind == "wo" }.reduce(0.0) { $0 + $1.amount }
        let old = mine.filter { $0.kind == "oadv" }.reduce(0.0) { $0 + $1.amount }
        return adv - ret - spent - trOut + trIn - written + old
    }

    /// Every name a custody balance can land on: the man the custody was handed to, the man a
    /// transfer went to, and the man who paid for a purchase out of his own pocket. The last one
    /// has no custody row of his own, so leaving him out of the list dropped his balance off the
    /// card: his advance was named and his purchase was not.
    static func custodyNames(_ doc: BattalionData) -> Set<String> {
        var names = Set(doc.custodies.map { $0.who })
        for c in doc.custodies where !c.to.isEmpty { names.insert(c.to) }
        for b in doc.buys where !b.cu.isEmpty { names.insert(b.cu) }
        return names.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    static func custodyHeld(_ doc: BattalionData) -> Double {
        custodyNames(doc).reduce(0.0) { $0 + custodyBalance(doc, $1) }
    }

    /// The custody figure cut the way a man reads it: what is in their hands, and what they owe.
    /// Adding the two into one number showed a mess holding 200 and owed 50 as «150» — a figure
    /// that is neither, and that hides the man who owes behind the one who holds. The suppliers'
    /// card already reads both sides apart; this is the same reading for العهد.
    static func custodySides(_ doc: BattalionData) -> (held: Double, owed: Double) {
        var held = 0.0
        var owed = 0.0
        for name in custodyNames(doc) {
            let balance = custodyBalance(doc, name)
            if balance > 0.005 { held += balance } else if balance < -0.005 { owed += -balance }
        }
        return (rd(held), rd(owed))
    }

    static func shortageRemaining(_ s: Shortage) -> Double {
        let paid = s.pays.reduce(0.0) { $0 + $1.amount }
        let got = s.got.reduce(0.0) { $0 + $1.v }
        return max(0, s.total - paid - got)
    }

    static func shortagesOwed(_ doc: BattalionData) -> Double {
        doc.shortages.reduce(0.0) { $0 + shortageRemaining($1) }
    }

    static func freeGuests(_ doc: BattalionData) -> Double {
        doc.meals.filter { $0.guest?.mode == "f" }
            .reduce(0.0) { $0 + MealEngine.guestCost($1) }
    }

    // MARK: accounts

    static func officerDue(_ doc: BattalionData, _ id: String) -> Double {
        doc.officerDues.filter { $0.officer == id }.reduce(0.0) { $0 + $1.amount }
    }

    /// A cylinder covers the period when one was bought in it, or when the mess is still
    /// drawing from one that holds money. Kept for the screens that say where the gas came
    /// from; no figure is charged or spared on the strength of it.
    static func cylinderCoversPeriod(_ doc: BattalionData) -> Bool {
        if doc.buys.contains(where: { $0.k == "gas" && $0.per == doc.per }) { return true }
        return doc.gasCylinders.contains { !$0.closed && $0.remainingCents > 0 }
    }

    /// A cost that follows the meals hands each officer his share by how many of the
    /// eater-meals he was in, in whole piastres, the odd ones on the last officer who ate.
    /// The shares always add up to the cost itself, so nothing is left over.
    static func weightedPiastres(_ total: Double, weights: [(id: String, w: Double)]) -> [String: Double] {
        let cents = Int((abs(total) * 100).rounded())
        let sum = weights.reduce(0.0) { $0 + $1.w }
        guard cents != 0, sum > 0 else { return [:] }
        var parts: [(String, Int)] = []
        var used = 0
        for (id, w) in weights where w > 0 {
            let c = Int((Double(cents) * w / sum).rounded(.down))
            parts.append((id, c))
            used += c
        }
        guard !parts.isEmpty else { return [:] }
        parts[parts.count - 1].1 += cents - used
        var out: [String: Double] = [:]
        for (id, c) in parts { out[id] = Double(c) / 100 * (total < 0 ? -1 : 1) }
        return out
    }

    static func accounts(_ doc: BattalionData, today: String = BooksTime.today()) -> Accounts {
        // The divisor is every man who was on the books for this period, which includes the men
        // who settled out during it. A settled man's share left with his settle: re-spreading the
        // pool over whoever is left charges the same money twice, and settling one officer moved
        // every other officer's debt — the one thing a settle must never do. A man who left
        // without settling is a different case and is not in this list: his share has no settle to
        // leave with, so the men still on the roll carry it, as before.
        let roll = doc.officers.map { $0.id }
        let settledOut = doc.settles.filter { $0.paid }.map { $0.officer }
        // sorted, not in roster order: the odd piastre lands on the same man every time the same
        // month is read, so a restore cannot move a piastre from one officer to another
        let periodRoll = (roll + settledOut.filter { id in !roll.contains(id) }).sorted()
        let n = Double(periodRoll.count)
        // the cash a guest paid at a subsidised meal is already in the drawer, so it is not spread
        // over the battalion a second time: only what is left of the meal is carried by the officers
        let subsTotal = doc.meals.filter { $0.sub }
            .reduce(0.0) { $0 + $1.total - MealEngine.guestCashShare($1) }
        // Gas and incidentals are the Mays's running costs, so they are shared over every
        // officer on the roll, not only over those who ate: a man who ate nothing all month
        // still lived off the same kitchen soap. A meal's own cost, a meal's gas and the waste
        // that was distributed over the meals follow the men who ate them. There is no typed
        // gas figure: gas reaches the men through the cylinder and the meals that used it.
        let indirect = miscTotal(doc)
        // A share of a monthly-average pool is a full share times the days he was here: the man who
        // joined on the 15th takes 17/31 of one, and what his days do not cover stays with the men
        // who were there all month. A man with no join date weighs one, so an older month reads
        // exactly as it did. His own meals, their gas and the waste over the meals still follow what
        // he actually ate — this is only the pools that are spread by the month.
        let weights: [String: Double] = periodRoll.reduce(into: [String: Double]()) { acc, id in
            let settled = doc.settles.first(where: { $0.officer == id && $0.paid })
            if let o = doc.officers.first(where: { $0.id == id }) {
                acc[id] = JoinDate.weight(doc, o, today: today)
            } else if let row = settled?.snapshot ?? nil {
                acc[id] = JoinDate.weight(doc, row, today: today)
            } else {
                acc[id] = 1
            }
        }
        // every share is handed out in whole piastres, the odd ones on the last officer, so the
        // shares add up to what was spent and a printed statement cannot miss a piastre
        let shareByOfficer = BooksEngine.weightedPiastreShares(indirect, ids: periodRoll, weights: weights)
        let subByOfficer = BooksEngine.weightedPiastreShares(subsTotal, ids: periodRoll, weights: weights)

        // An eater is written as his id, but rows from before that link — and rows written by the
        // movement screen — carry his name. Reading the name as an id charged nobody, and two men
        // who share a name would have shared one charge (item 13). The id is asked for first, and
        // the name is only how it is found.
        let officerIDs = Set(doc.officers.map { $0.id })
        var idByName: [String: String] = [:]
        for officer in doc.officers where idByName[officer.name] == nil {
            idByName[officer.name] = officer.id
        }
        func eaterID(_ written: String) -> String {
            if officerIDs.contains(written) { return written }
            return idByName[written] ?? written
        }

        var own: [String: Double] = [:]
        var mealCount: [String: Double] = [:]
        var gasByOfficer: [String: Double] = [:]
        for m in doc.meals {
            // his own share of the meal, in whole piastres, with the odd piastres on the last
            // eater, so the shares add up to the meal exactly (MealEngine.split)
            let parts = MealEngine.split(m)
            for (i, written) in m.eaters.enumerated() {
                let id = eaterID(written)
                mealCount[id, default: 0] += 1
                if !m.sub, i < parts.heads.count { own[id, default: 0] += parts.heads[i] }
                gasByOfficer[id, default: 0] += gasShare(m, id)
            }
            if m.guest?.mode == "o", !m.sub, let host = m.guest?.host {
                // the host is written the same way an eater is: an id, or a name in older rows
                own[eaterID(host), default: 0] += MealEngine.guestCost(m)
            }
        }
        let portions = doc.meals.reduce(0.0) { $0 + Double($1.eaters.count) }
        // waste «موزّع على الوجبات» follows the meals that consumed it, not the roll: a man who
        // ate half the eater-meals carries half of it, and a man who ate nothing carries none
        let wasteByOfficer = weightedPiastres(wasteDistributed(doc),
                                             weights: periodRoll.map { ($0, mealCount[$0] ?? 0) })
        let divisor = n
        let rate = divisor != 0 ? indirect / divisor : 0
        let share = n != 0 ? subsTotal / n : 0

        var rows: [AccountRow] = []
        for o in doc.officers {
            let count = mealCount[o.id] ?? 0
            let gas = gasByOfficer[o.id] ?? 0
            // his share of gas and incidentals as an officer on the roll, his share of the
            // distributed waste by the meals he ate, and whatever his own meals drew from the
            // cylinder
            let nc = (shareByOfficer[o.id] ?? 0) + (wasteByOfficer[o.id] ?? 0) + gas
            let officerShare = (subByOfficer[o.id] ?? 0) + nc
            // a settle that was paid closes his account: what he consumed and what he paid are
            // both settled by it, so nothing of his is left standing on any screen
            let closed = SettleEngine.closedByPaidSettle(doc, officerID: o.id)
            let opening = (doc.open[o.id] ?? 0) + officerDue(doc, o.id)
            let paid = doc.pays.filter { $0.officer == o.id }.reduce(0.0) { $0 + $1.amount }
            let total = (own[o.id] ?? 0) + officerShare + opening
            rows.append(AccountRow(officerID: o.id, name: o.name, own: own[o.id] ?? 0, meals: count, gas: gas,
                                   nc: nc, share: officerShare, opening: opening, paid: paid,
                                   total: total, balance: closed ? 0 : total - paid,
                                   feePaid: FinanceEngine.feePaid(doc, o),
                                   takenBack: FinanceEngine.settleTakenBack(doc, officerID: o.id),
                                   standing: closed ? 0 : total - paid - FinanceEngine.feePaid(doc, o)))
        }
        return Accounts(count: Double(roll.count), subsTotal: subsTotal, indirectTotal: indirect,
                        portions: portions, rate: rate, share: share, rows: rows)
    }

    static func debts(_ doc: BattalionData) -> [String: Double] {
        var m: [String: Double] = [:]
        for d in doc.supplierDebts where !d.who.isEmpty { m[d.who, default: 0] += d.amount }
        for b in doc.buys where !b.who.isEmpty { m[b.who, default: 0] += b.total - b.paid }
        // a departure settlement is money out of the drawer, not a payment against a supplier's
        // debt: counted here it would read as «سداد زيادة» on a man who owes nothing
        for s in doc.spends where s.k != "settle" { m[s.who, default: 0] -= s.amount }
        return m
    }

    /// What one supplier's account comes to, read the way his own sheet reads it: the opening debt
    /// standing in his name, plus what is still unpaid on his purchases, less what the drawer has
    /// paid him. It is the same figure the suppliers list prints on his row and the closing card
    /// carries, because all three ask `debts()`.
    ///
    /// The sheet used to add up the unpaid purchases alone: a supplier carrying a 600 opening debt
    /// and a purchase paid in full read «المستحق له ٠», and a supplier who had already been paid
    /// read the whole price of his goods. Two numbers for one man on two screens.
    static func supplierTotal(_ doc: BattalionData, supplier: String) -> Double {
        rd(debts(doc)[supplier] ?? 0)
    }

    /// How a supplier's account reads on his own sheet. `net` is the money as it stands (negative
    /// when the drawer has paid him more than he was owed), `value` is what the sheet prints, and
    /// the label says which of the three it is.
    struct SupplierStanding {
        let net: Double
        let label: String
        let value: Double
        var overpaid: Bool { net < -0.005 }
    }

    static func supplierStanding(_ doc: BattalionData, supplier: String) -> SupplierStanding {
        let net = supplierTotal(doc, supplier: supplier)
        if net > 0.005 { return SupplierStanding(net: net, label: "المستحق له", value: net) }
        if net < -0.005 { return SupplierStanding(net: net, label: "دفعنا أكتر من المستحق", value: -net) }
        return SupplierStanding(net: 0, label: "مفيش مستحق", value: 0)
    }

    /// The day the money still standing on a supplier's account was first owed.
    ///
    /// A payment the drawer makes to a supplier is a spend against his name: it does not sit on any
    /// one purchase, so `buy.paid` alone cannot say which buy is still open. The allocation is done
    /// here, the way a shop settles: every payment clears the oldest purchase still open, and
    /// whatever is left over stands on the newest ones. So a January buy of 1,000 and a December buy
    /// of 500 with 1,000 paid in December leaves December's 500 open, and the age comes from
    /// December — which is the same money `debts()` reports.
    ///
    /// An opening debt carries no day in the document (`SupplierDebt` is a name and an amount), so a
    /// supplier whose debt is all opening has no age to report and this returns nil. A supplier who
    /// has paid everything, or paid more than he was owed, has nothing open either.
    static func oldestOpenBuyDate(_ doc: BattalionData, supplier: String) -> Date? {
        let buys: [(day: Date, open: Double)] = doc.buys
            .filter { $0.who == supplier && !$0.d.isEmpty }
            .compactMap { buy in
                guard let day = DayText.date(buy.d) else { return nil }
                return (day, buy.total - buy.paid)
            }
            .sorted { $0.day < $1.day }
        guard !buys.isEmpty else { return nil }
        // every payment he has made, as one figure: how they were spaced does not change what is
        // left, only how much of the oldest purchases they closed
        var left = doc.spends
            .filter { $0.who == supplier && $0.k != "settle" }
            .reduce(0.0) { $0 + $1.amount }
        for buy in buys {
            var open = buy.open
            if left > 0.005 && open > 0.005 {
                let take = min(open, left)
                open -= take
                left -= take
            }
            if open > 0.005 { return buy.day }
        }
        return nil
    }

    static func departedOwed(_ doc: BattalionData) -> Double {
        doc.gone.filter { $0.how == "debt" }.reduce(0.0) { $0 + rd($1.amount) }
    }

    // MARK: reconciliation

    static func recon(_ doc: BattalionData, stockValue: Double) -> Recon {
        let acc = accounts(doc)
        // Every man's whole balance, including whatever he carried in. A balance folded into his
        // opening at the last close is still his debt until he pays it, so it stays on
        // «اللي على الضباط» and on ليّا instead of dropping off the card at the close.
        var owe = 0.0
        var oweGross = 0.0
        var oweCredit = 0.0
        for row in acc.rows {
            owe += row.balance
            if row.balance > 0 { oweGross += row.balance } else { oweCredit += row.balance }
        }
        let officerOwedGross = rd(oweGross)
        let officerOwedCredit = rd(oweCredit)

        let departed = departedOwed(doc)
        owe += departed
        oweGross += max(0, departed)
        oweCredit += min(0, departed)

        var owedToSuppliers = 0.0
        var heldBySuppliers = 0.0
        for value in debts(doc).values {
            if value > 0 { owedToSuppliers += value } else { heldBySuppliers += value }
        }
        let supplier = rd(owedToSuppliers)
        let supplierCredit = rd(heldBySuppliers)
        let misc = miscInventory(doc).values.reduce(0.0) { $0 + $1.remainingValue }

        // the fee money still standing: a paid settle discharges the fee with the rest of the
        // account, and the cash it turned into has left the drawer, so a source that kept counting
        // it outlived its own money and opened the card's gap by its whole amount
        let base = FinanceEngine.depositsStanding(doc)
        // what the last month close carried in, not a zero: without it the sources side is
        // short by the carried amount after the first close, and a real gap looks legitimate
        let carried = rd(doc.carried)
        let cashNow = FinanceEngine.cash(doc)
        // the web app's recon(): expObl = base + ob − sv − mv − gas − owe + pay − wl − ch − so − gf
        // plus its mvIn − mvOut, which this app does not have: a free movement in or out of the
        // drawer is gone, so there is no such term to add.
        let obligations = rd(base + carried - stockValue - misc - gasBalance(doc) - owe
                             + supplier + supplierCredit
                             - wasteLoss(doc) - custodyHeld(doc) - shortagesOwed(doc) - freeGuests(doc))
        return Recon(stockValue: stockValue,
                     miscRemaining: misc,
                     gasRemaining: gasBalance(doc),
                     owed: owe,
                     owedGross: rd(oweGross),
                     owedCredit: rd(oweCredit),
                     officerOwedGross: officerOwedGross,
                     officerOwedCredit: officerOwedCredit,
                     supplierDebt: supplier,
                     supplierCredit: supplierCredit,
                     depositsInDrawer: base,
                     carried: carried,
                     wasteLoss: wasteLoss(doc),
                     freeGuests: freeGuests(doc),
                     custodyHeld: custodyHeld(doc),
                     shortagesOwed: shortagesOwed(doc),
                     expectedCash: cashNow,
                     expectedObligations: obligations,
                     systemDiff: rd(obligations - cashNow))
    }

    /// A man who has left can still owe the mess money, and that is an asset like any other — but it
    /// is not «اللي على الضباط»: he is off the roll, and a line with that word has to mean the men who
    /// are on it. His debt gets its own line, named for what it is, and only when there is one.
    private static func departedLine(_ doc: BattalionData) -> [BalanceLine] {
        var out: [BalanceLine] = []
        let owed = rd(departedOwed(doc))
        if abs(owed) > 0.005 {
            out.append(BalanceLine(label: "اللي على ضابط مشي (دين مسجّل عليه)", value: owed))
        }
        // A man settled out takes his أساسي with him: the settle pays his net, his account less
        // his fee, so the fee is spent inside the mess on his own food and never comes back out.
        // Without this line side A drops by exactly his fee the moment he settles — five men
        // settled alone moved it by −750 every time — and the card reports a shortage that is not
        // there. The fee stays in the equation, named for what happened to it.
        let fees = rd(FinanceEngine.depositsOfDeparted(doc))
        if abs(fees) > 0.005 {
            out.append(BalanceLine(label: "أساسي ضابط مشي — اتصرف في حسابه", value: fees))
        }
        return out
    }

    /// Each person's custody balance, the same figure the audit names: money in his hand when
    /// it is positive, money the mess owes him when it is negative. A row with nobody on it is
    /// not a person the screen can name, so empty names are left out.
    static func custodyByPerson(_ doc: BattalionData) -> [BalanceLine] {
        custodyNames(doc)
            .map { BalanceLine(label: $0, value: rd(custodyBalance(doc, $0))) }
            .filter { abs($0.value) > 0.005 }
            .sorted { $0.label < $1.label }
    }

    /// التقفيل as the card he reads it on: ليّا is everything the mess holds and is owed,
    /// عليّا is what it owes the suppliers, and the difference is the mess's own money. It has to
    /// come to the same figure as what the officers actually paid in and is still standing, plus what
    /// last month carried, less what was lost as waste or eaten by guests the mess paid for. Every
    /// one of those terms is carried on the card so the screen can print it, never apply it quietly.
    static func closingCard(_ doc: BattalionData, stockValue: Double, counted: Double?) -> ClosingCard {
        let s = sides(doc, stockValue: stockValue, counted: counted)
        let r = recon(doc, stockValue: stockValue)
        let aleyya = [BalanceLine(label: "مين له فلوس عندنا (بضاعة ما اتدفعتش)", value: r.supplierDebt)]
        let liyyaTotal = s.assetsTotal
        let aleyyaTotal = rd(aleyya.reduce(0.0) { $0 + $1.value })
        return ClosingCard(collected: r.depositsInDrawer,
                           liyya: s.assets,
                           liyyaTotal: liyyaTotal,
                           aleyya: aleyya,
                           aleyyaTotal: aleyyaTotal,
                           mess: rd(liyyaTotal - aleyyaTotal),
                           carried: r.carried,
                           wasteLoss: r.wasteLoss,
                           freeGuests: r.freeGuests,
                           wasteDistributed: rd(wasteDistributed(doc)),
                           custody: custodyByPerson(doc),
                           mineTotal: rd(r.depositsInDrawer + r.carried - r.wasteLoss - r.freeGuests))
    }

    static func sides(_ doc: BattalionData, stockValue: Double, counted: Double?) -> BalanceSides {
        let r = recon(doc, stockValue: stockValue)
        let has = counted != nil
        let cashNow = counted ?? FinanceEngine.cash(doc)

        let assets = [
            BalanceLine(label: "كاش في الخزنة" + (has ? " (بعد العدّ)" : " (المسجّل في الدفتر)"), value: cashNow),
            BalanceLine(label: "بضاعة في المخزن", value: r.stockValue),
            BalanceLine(label: "نثريات متبقية", value: r.miscRemaining),
            BalanceLine(label: "غاز متبقي في الأنبوبة", value: r.gasRemaining),
            BalanceLine(label: "عهد بره الخزنة", value: r.custodyHeld),
            BalanceLine(label: "عجز مستحق على العساكر", value: r.shortagesOwed),
            // his whole balance, before his أساسي is deducted: the fee he paid is standing on the
            // sources side of this same card as «أساسي الميس اللي دخل الخزنة», so taking it off here
            // as well would count it twice and the card would be out by the fees. The label says
            // which figure it is, so it cannot be read against «متبقى على الضباط» on الرئيسية, which
            // answers the other question: what is still to collect after the prepayment.
            BalanceLine(label: "اللي على الضباط قبل أساسي الميس اللي دفعوه (أكلهم ونثرياتهم والمرحّل)",
                        value: r.officerOwedGross),
            BalanceLine(label: "أرصدة ليهم عند الميس", value: r.officerOwedCredit)
        ] + departedLine(doc)
        var sources = [
            BalanceLine(label: "أساسي الميس اللي دخل الخزنة", value: r.depositsInDrawer),
            BalanceLine(label: "رصيد مرحّل من الشهر اللي فات (فلوس الميس)", value: r.carried),
            BalanceLine(label: "ديون الموردين (بضاعة اتدفعتش)", value: r.supplierDebt)
        ]
        // a supplier the mess has overpaid holds the mess's money: without its own line the clamp
        // to zero on the debt side made the card read short by exactly that amount. A zero takes no
        // row, so it appears only when there is something in it.
        if abs(r.supplierCredit) > 0.005 {
            sources.append(BalanceLine(label: "أرصدة لنا عند الموردين (دفعنا أكتر من المستحق)",
                                       value: r.supplierCredit))
        }
        sources.append(BalanceLine(label: "− هالك وتالف", value: -r.wasteLoss))
        sources.append(BalanceLine(label: "− ضيوف على الميس", value: -r.freeGuests))
        let sA = rd(assets.reduce(0.0) { $0 + $1.value })
        let sB = rd(sources.reduce(0.0) { $0 + $1.value })
        return BalanceSides(assets: assets, sources: sources, assetsTotal: sA, sourcesTotal: sB,
                            gap: rd(sA - sB), counted: has)
    }
}

/// بداية الحساب: الطرفين لازم يتساووا.
/// الموجود + اللي على الناس − اللي دخل الميس − اللي على الميس للموردين.
/// البضاعة اللي اتشترت على الحساب موجودة في المخزن وعليها دين للمورد، فالدين هو اللي بيقابلها.
/// من غير الطرح ده المخزون اللي على الحساب بيبان زيادة مش متقابلة، والفرق يطلع بالظبط قيمة الدين.
enum OpeningMath {
    static func gap(exists: Double, onPeople: Double, lost: Double,
                    intoMays: Double, supplierDebt: Double) -> Double {
        exists + onPeople + lost - intoMays - supplierDebt
    }
}
