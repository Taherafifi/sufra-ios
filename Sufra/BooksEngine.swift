import Foundation

/// The Mays's books: every pound has two sides. A port of the web app's double-entry journal
/// (its BKA chart of accounts, bkPost, bkFlow and bkSnap) and of the fourteen movement types
/// it offers in حركة جديدة.
///
/// The journal lives in the document under `books`, exactly as the web app stores it:
/// `{ open: bool, at: string, entries: [ { id, d, t, dr: [[account, amount]], cr: [[...]], tag } ] }`.
/// Accounts are either one of the seven fixed names or a named one with a prefix:
/// «ضابط:اسم», «عهد:اسم», «مورد:اسم», «عسكري:اسم», «زيادة:جرد».
enum BooksEngine {

    // MARK: - accounts

    static let cash = "الخزنة"
    static let custody = "عهد"
    static let stock = "بضاعة"
    static let gas = "غاز"
    static let deposits = "أساسي الميس"
    static let loss = "خسائر"
    static let equity = "حق الميس"
    static let misc = "نثريات"

    static let officerPrefix = "ضابط:"
    static let custodyPrefix = "عهد:"
    static let supplierPrefix = "مورد:"
    static let soldierPrefix = "عسكري:"

    /// The name a person reads for an account: the prefix says whose it is, so it is not shown.
    static func name(_ account: String) -> String {
        var t = account
        for p in [officerPrefix, custodyPrefix, supplierPrefix, soldierPrefix, "زيادة:"] {
            t = t.replacingOccurrences(of: p, with: "")
        }
        if account.hasPrefix(custodyPrefix) { return "عهدة " + t }
        if account.hasPrefix(soldierPrefix) { return "عسكري " + t }
        return t
    }

    // MARK: - entries

    struct Line {
        let account: String
        let amount: Double
    }

    struct Entry {
        let id: String
        let d: String
        let t: String
        let tag: String
        let dr: [Line]
        let cr: [Line]
    }

    /// Money out of a decoded document. The web stores plain numbers; a hand-edited or older
    /// document may carry a string, and a whole number may decode as an Int.
    static func money(_ value: Any?) -> Double {
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber { return n.doubleValue }
        if let s = value as? String { return Double(s.trimmingCharacters(in: .whitespaces)) ?? 0 }
        return 0
    }

    private static func lines(_ value: Any?) -> [Line] {
        guard let rows = value as? [[Any]] else { return [] }
        return rows.compactMap { row in
            guard let account = row.first as? String else { return nil }
            let amount = money(row.count > 1 ? row[1] : nil)
            return Line(account: account, amount: amount)
        }
    }

    /// `open` is the key. `opened` is what an older build wrote instead, kept here so a book he
    /// opened with it reads as open rather than as a book that was never started.
    static func isOpen(_ raw: [String: Any]) -> Bool {
        guard let books = raw["books"] as? [String: Any] else { return false }
        if let open = books["open"] as? Bool { return open }
        return (books["opened"] as? Bool) ?? false
    }

    static func entries(_ raw: [String: Any]) -> [Entry] {
        guard let books = raw["books"] as? [String: Any],
              let rows = books["entries"] as? [[String: Any]] else { return [] }
        return rows.map { row in
            Entry(id: (row["id"] as? String) ?? "",
                  d: (row["d"] as? String) ?? "",
                  t: (row["t"] as? String) ?? "",
                  tag: (row["tag"] as? String) ?? "",
                  dr: lines(row["dr"]),
                  cr: lines(row["cr"]))
        }
    }

    // MARK: - balances

    static func balance(_ raw: [String: Any], _ account: String) -> Double {
        var total = 0.0
        for e in entries(raw) {
            for line in e.dr where line.account == account { total += line.amount }
            for line in e.cr where line.account == account { total -= line.amount }
        }
        return rd(total)
    }

    /// Every named account under one prefix, with its net movement.
    static func namedTotals(_ raw: [String: Any], _ prefix: String) -> [String: Double] {
        var out: [String: Double] = [:]
        for e in entries(raw) {
            for line in e.dr where line.account.hasPrefix(prefix) {
                out[line.account] = rd((out[line.account] ?? 0) + line.amount)
            }
            for line in e.cr where line.account.hasPrefix(prefix) {
                out[line.account] = rd((out[line.account] ?? 0) - line.amount)
            }
        }
        return out
    }

    static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// What the books say the Mays is worth, split the way the web app splits it.
    struct Snapshot {
        let cash: Double
        let custody: Double
        let stock: Double
        let gas: Double
        let losses: Double
        let deposits: Double
        let equity: Double
        let owedByOfficers: Double
        let owedToOfficers: Double
        let owedBySoldiers: Double
        let owedBySuppliers: Double
        let owedToSuppliers: Double
        let held: Double
        let claims: Double
        let left: Double
        let inflow: Double
        let difference: Double
    }

    static func snapshot(_ raw: [String: Any]) -> Snapshot {
        let officers = namedTotals(raw, officerPrefix)
        let soldiers = namedTotals(raw, soldierPrefix)
        let suppliers = namedTotals(raw, supplierPrefix)

        let positive = officers.values.reduce(0.0) { $0 + max(0, $1) }
        let negative = officers.values.reduce(0.0) { $0 + max(0, -$1) }
        let soldierDebt = soldiers.values.reduce(0.0) { $0 + max(0, $1) }
        let supplierDebt = suppliers.values.reduce(0.0) { $0 + max(0, $1) }
        let supplierCredit = suppliers.values.reduce(0.0) { $0 + max(0, -$1) }
        let custodyNamed = namedTotals(raw, custodyPrefix).values.reduce(0.0) { $0 + $1 }

        let cashNow = balance(raw, cash)
        let custodyNow = rd(balance(raw, custody) + custodyNamed)
        let stockNow = balance(raw, stock)
        let gasNow = balance(raw, gas)
        let lossNow = balance(raw, loss)
        // deposits and equity are credits, so their balance is negative: flip it to read as a
        // positive figure, and show nothing at all when the books have never been opened
        let dep = balance(raw, deposits)
        let eq = balance(raw, equity)
        let depositsNow = dep == 0 ? 0 : -dep
        let equityNow = eq == 0 ? 0 : -eq

        let held = rd(cashNow + custodyNow + stockNow + gasNow)
        let claims = rd(positive + soldierDebt + supplierDebt)
        let left = rd(held + claims + lossNow)
        let inflow = rd(depositsNow + negative + supplierCredit + equityNow)

        return Snapshot(cash: cashNow, custody: custodyNow, stock: stockNow, gas: gasNow,
                        losses: lossNow, deposits: depositsNow, equity: equityNow,
                        owedByOfficers: rd(positive), owedToOfficers: rd(negative),
                        owedBySoldiers: rd(soldierDebt), owedBySuppliers: rd(supplierDebt),
                        owedToSuppliers: rd(supplierCredit),
                        held: held, claims: claims, left: left, inflow: inflow,
                        difference: rd(left - inflow))
    }

    /// Which way the money went, in the words the web app uses: the drawer first when it is
    /// one of the two sides, otherwise the credit side then the debit side.
    static func flow(_ e: Entry) -> (from: String, to: String) {
        let dr = e.dr.filter { $0.account != equity }
        let cr = e.cr.filter { $0.account != equity }
        func label(_ lines: [Line]) -> String {
            lines.map { name($0.account) + " " + NumberText.plain($0.amount) }.joined(separator: " · ")
        }
        if let cashOut = cr.first(where: { $0.account == cash }) {
            return ("الخزنة " + NumberText.plain(cashOut.amount), label(dr))
        }
        if let cashIn = dr.first(where: { $0.account == cash }) {
            return (label(cr), "الخزنة " + NumberText.plain(cashIn.amount))
        }
        return (label(cr), label(dr))
    }

    // MARK: - the fourteen movement types

    struct Kind {
        let key: String
        let label: String
        /// the heading over the amount field, when it is not simply «المبلغ»
        let amountLabel: String
        let needsOfficer: Bool
        let needsWho: Bool
        let whoLabel: String
        let needsItem: Bool
        let itemLabel: String
        let needsEaters: Bool
    }

    static let kinds: [Kind] = [
        Kind(key: "bas", label: "أساسي الميس مستحق على ضابط", amountLabel: "المبلغ",
             needsOfficer: true, needsWho: false, whoLabel: "", needsItem: false, itemLabel: "", needsEaters: false),
        Kind(key: "pay", label: "دفعة من ضابط", amountLabel: "المبلغ",
             needsOfficer: true, needsWho: false, whoLabel: "", needsItem: false, itemLabel: "", needsEaters: false),
        Kind(key: "buyc", label: "شراء كاش من الخزنة", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: false, whoLabel: "", needsItem: true, itemLabel: "الصنف", needsEaters: false),
        Kind(key: "buycr", label: "شراء آجل على مورد", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: true, whoLabel: "المورد", needsItem: true, itemLabel: "الصنف", needsEaters: false),
        Kind(key: "buycu", label: "شراء من عهدة", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: true, whoLabel: "الشخص", needsItem: true, itemLabel: "الصنف", needsEaters: false),
        Kind(key: "spay", label: "سداد لمورد", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: true, whoLabel: "المورد", needsItem: false, itemLabel: "", needsEaters: false),
        Kind(key: "cuout", label: "عهدة خارجة من الخزنة", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: true, whoLabel: "الشخص", needsItem: false, itemLabel: "", needsEaters: false),
        Kind(key: "cuin", label: "عهدة راجعة للخزنة", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: true, whoLabel: "الشخص", needsItem: false, itemLabel: "", needsEaters: false),
        Kind(key: "meal", label: "وجبة", amountLabel: "تكلفة الوجبة",
             needsOfficer: false, needsWho: false, whoLabel: "", needsItem: true, itemLabel: "اسم الوجبة", needsEaters: true),
        Kind(key: "gasbuy", label: "أنبوبة غاز كاش", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: false, whoLabel: "", needsItem: false, itemLabel: "", needsEaters: false),
        Kind(key: "gasuse", label: "غاز مستهلك", amountLabel: "قيمة الغاز المستهلك",
             needsOfficer: false, needsWho: false, whoLabel: "", needsItem: false, itemLabel: "", needsEaters: true),
        Kind(key: "waste", label: "هالك", amountLabel: "قيمة الهالك",
             needsOfficer: false, needsWho: false, whoLabel: "", needsItem: true, itemLabel: "الصنف", needsEaters: false),
        Kind(key: "short", label: "عجز على عسكري", amountLabel: "المبلغ",
             needsOfficer: false, needsWho: true, whoLabel: "اسم العسكري", needsItem: false, itemLabel: "", needsEaters: false),
        Kind(key: "count", label: "جرد الخزنة", amountLabel: "اللي عدّيته في الخزنة",
             needsOfficer: false, needsWho: false, whoLabel: "", needsItem: false, itemLabel: "", needsEaters: false)
    ]

    static func kind(_ key: String) -> Kind {
        kinds.first { $0.key == key } ?? kinds[0]
    }

    struct Input {
        var officer = ""
        var who = ""
        var item = ""
        var amount: Double = 0
        var eaters: [String] = []
        var guests: Double = 0
        /// the drawer as the books already have it, for جرد الخزنة
        var countedCash: Double = 0
    }

    struct Built {
        let title: String
        let dr: [Line]
        let cr: [Line]
        let error: String

        var ok: Bool { error.isEmpty }
        var debitTotal: Double { BooksEngine.rd(dr.reduce(0.0) { $0 + $1.amount }) }
        var creditTotal: Double { BooksEngine.rd(cr.reduce(0.0) { $0 + $1.amount }) }
        var balanced: Bool { abs(debitTotal - creditTotal) <= 0.005 }
    }

    private static func failed(_ why: String) -> Built {
        Built(title: "", dr: [], cr: [], error: why)
    }

    /// An amount split into whole piastres, one share each, with whatever will not divide
    /// going to the last one: «القرش ده عادي اخر واحد ياخده». The shares add up to the amount
    /// exactly, so the entry still balances and no piastre is left without an owner.
    /// The day close splits its difference the same way (see DailyCloseView.allocateEvenly), so
    /// the same man takes the odd piastre on both screens.
    static func piastreShares(_ amount: Double, count: Int) -> [Double] {
        guard count > 0 else { return [] }
        let cents = Int((abs(amount) * 100).rounded())
        let base = cents / count
        let leftover = cents % count
        return (0..<count).map { i in
            let c = base + (i == count - 1 ? leftover : 0)
            return Double(c) / 100 * (amount < 0 ? -1 : 1)
        }
    }

    /// The same split, weighted by the days each man was in the mess: a man who joined on the 15th
    /// of a 31-day month takes his days of a full share, and whatever his days do not cover stays
    /// with the men who were there all month, split equally between them. A full share is the
    /// amount over the men on the books, so the weights only move money between them and the shares
    /// still add up to the amount exactly.
    ///
    /// Every weight of one is the plain split, piastre for piastre, so a month with nobody joining
    /// reads exactly as it did before this rule existed.
    static func weightedPiastreShares(_ amount: Double, ids: [String],
                                      weights: [String: Double]) -> [String: Double] {
        guard !ids.isEmpty else { return [:] }
        let full = ids.filter { (weights[$0] ?? 1) >= 0.9999 }
        if full.count == ids.count { return splitByID(amount, ids: ids) }
        let sign: Double = amount < 0 ? -1 : 1
        let cents = Int((abs(amount) * 100).rounded())
        let share = Double(cents) / Double(ids.count)
        var out: [String: Int] = [:]
        var used = 0
        for id in ids {
            let c = Int((share * min(max(weights[id] ?? 1, 0), 1)).rounded(.down))
            out[id] = c
            used += c
        }
        // what their days did not cover goes back to the men who were there all month
        let holders = full.isEmpty ? ids : full
        var rest = cents - used
        if rest > 0 {
            let each = rest / holders.count
            if each > 0 {
                for id in holders { out[id, default: 0] += each }
                rest -= each * holders.count
            }
            if rest > 0 { out[holders[holders.count - 1], default: 0] += rest }
        }
        return out.reduce(into: [String: Double]()) { acc, pair in
            acc[pair.key] = Double(pair.value) / 100 * sign
        }
    }

    /// The plain split as a dictionary keyed by officer id, same order and same odd-piastre rule.
    static func splitByID(_ amount: Double, ids: [String]) -> [String: Double] {
        let shares = piastreShares(amount, count: ids.count)
        var out: [String: Double] = [:]
        for (i, id) in ids.enumerated() where i < shares.count { out[id] = shares[i] }
        return out
    }

    /// One movement turned into its two sides, exactly the way the web app's bkBuild does it.
    static func build(_ key: String, _ input: Input) -> Built {
        // A required field left blank used to be written as «بدون اسم»: an entry posted to a person
        // who does not exist, with nothing on the screen saying a field was missing. The kind
        // itself says which fields it needs, so the refusal is the same list the form shows.
        let kind = kind(key)
        let person = input.officer.trimmingCharacters(in: .whitespaces)
        let who = input.who.trimmingCharacters(in: .whitespaces)
        let item = input.item.trimmingCharacters(in: .whitespaces)
        if kind.needsOfficer && person.isEmpty { return failed("اختار الضابط") }
        if kind.needsWho && who.isEmpty {
            return failed("اكتب " + (kind.whoLabel.isEmpty ? "الاسم" : kind.whoLabel))
        }
        if kind.needsItem && item.isEmpty {
            return failed("اكتب " + (kind.itemLabel.isEmpty ? "الصنف" : kind.itemLabel))
        }

        let v = rd(input.amount)

        switch key {
        case "bas":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "أساسي الميس " + person + " مستحق",
                         dr: [Line(account: officerPrefix + person, amount: v)],
                         cr: [Line(account: deposits, amount: v)], error: "")

        case "pay":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "دفعة من " + person,
                         dr: [Line(account: cash, amount: v)],
                         cr: [Line(account: officerPrefix + person, amount: v)], error: "")

        case "buyc":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "شراء " + item + " كاش",
                         dr: [Line(account: stock, amount: v)],
                         cr: [Line(account: cash, amount: v)], error: "")

        case "buycr":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "شراء " + item + " آجل",
                         dr: [Line(account: stock, amount: v)],
                         cr: [Line(account: supplierPrefix + who, amount: v)], error: "")

        case "buycu":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "شراء " + item + " من عهدة " + who,
                         dr: [Line(account: stock, amount: v)],
                         cr: [Line(account: custodyPrefix + who, amount: v)], error: "")

        case "spay":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "سداد لـ " + who,
                         dr: [Line(account: supplierPrefix + who, amount: v)],
                         cr: [Line(account: cash, amount: v)], error: "")

        case "cuout":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "عهدة لـ " + who,
                         dr: [Line(account: custodyPrefix + who, amount: v)],
                         cr: [Line(account: cash, amount: v)], error: "")

        case "cuin":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "عهدة راجعة من " + who,
                         dr: [Line(account: cash, amount: v)],
                         cr: [Line(account: custodyPrefix + who, amount: v)], error: "")

        case "meal":
            guard v > 0 else { return failed("اكتب تكلفة الوجبة") }
            let eaters = input.eaters
            let guests = max(0, input.guests)
            guard !eaters.isEmpty || guests > 0 else { return failed("اختار مين أكل") }
            let people = eaters.count + Int(guests.rounded())
            // the same split the accounts use: every officer the per-head figure in whole
            // piastres and the last officer taking the remainder, so the officers' shares plus
            // the guests' part are the meal exactly and not a piastre more
            let units = Double(max(1, people))
            let cents = (v * 100).rounded()
            let base = (cents / units).rounded(.down)
            var shares = Array(repeating: base / 100, count: eaters.count)
            if !eaters.isEmpty { shares[eaters.count - 1] = (cents - base * (units - 1)) / 100 }
            let charged = rd(shares.reduce(0.0) { $0 + $1 })
            var dr = eaters.enumerated().map { Line(account: officerPrefix + $1, amount: shares[$0]) }
            // What is left of the cost after the officers' shares is the guests' part: the odd
            // piastre went to the last officer, so the shares plus this add up to v exactly and
            // the food left stock at exactly v.
            let rest = rd(v - charged)
            if rest != 0 {
                dr.append(Line(account: loss, amount: rest))
            }
            return Built(title: "وجبة " + (input.item.isEmpty ? "" : input.item),
                         dr: dr, cr: [Line(account: stock, amount: v)], error: "")

        case "gasbuy":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "أنبوبة غاز",
                         dr: [Line(account: gas, amount: v)],
                         cr: [Line(account: cash, amount: v)], error: "")

        case "gasuse":
            guard v > 0 else { return failed("اكتب قيمة الغاز المستهلك") }
            guard !input.eaters.isEmpty else { return failed("اختار اللي أكلوا") }
            let shares = piastreShares(v, count: input.eaters.count)
            // the gas account is credited with what the officers were actually charged, and
            // that is the whole value consumed: the last man carries the odd piastre
            let charged = rd(shares.reduce(0.0) { $0 + $1 })
            return Built(title: "غاز مستهلك",
                         dr: input.eaters.enumerated().map { Line(account: officerPrefix + $1, amount: shares[$0]) },
                         cr: [Line(account: gas, amount: charged)], error: "")

        case "waste":
            guard v > 0 else { return failed("اكتب قيمة الهالك") }
            return Built(title: "هالك " + (input.item.isEmpty ? "" : input.item),
                         dr: [Line(account: loss, amount: v)],
                         cr: [Line(account: stock, amount: v)], error: "")

        case "short":
            guard v > 0 else { return failed("اكتب المبلغ") }
            return Built(title: "عجز على " + who,
                         dr: [Line(account: soldierPrefix + who, amount: v)],
                         cr: [Line(account: cash, amount: v)], error: "")

        case "count":
            // zero is a count: a drawer emptied out, or a month that opens with nothing in it, is
            // a drawer somebody counted. Refusing it left a month with an empty drawer with no way
            // to record a count at all, and the close waiting on one for good.
            guard v >= 0 else { return failed("اكتب اللي عدّيته") }
            let diff = rd(v - input.countedCash)
            guard abs(diff) > 0.005 else { return failed("العدّ مطابق للمسجل، مفيش حركة") }
            if diff < 0 {
                let short = rd(-diff)
                return Built(title: "عجز جرد " + NumberText.plain(short),
                             dr: [Line(account: loss, amount: short)],
                             cr: [Line(account: cash, amount: short)], error: "")
            }
            return Built(title: "زيادة جرد " + NumberText.plain(diff),
                         dr: [Line(account: cash, amount: diff)],
                         cr: [Line(account: "زيادة:جرد", amount: diff)], error: "")

        default:
            return failed("نوع الحركة مش معروف")
        }
    }
}

extension BooksEngine {

    /// The journal the document itself makes — derived, not hand-written.
    ///
    /// The books were a separate journal somebody kept by hand: a purchase, a meal, a waste and a
    /// cylinder never reached them, so `snapshot.difference` was the sum of everything the document
    /// did outside the books. This reads the document and posts what it did, in the same accounts
    /// `BalanceEngine.recon` counts, so the two sides can be made to agree instead of drifting.
    ///
    /// The first slice is the drawer: every pound that enters or leaves it, against the account it
    /// came from or went to. `postedCash` is asserted against `FinanceEngine.cash` — the journal's
    /// cash must be the drawer the rest of the app reads, or the journal is a second opinion.
    static func posted(_ doc: BattalionData) -> [Entry] {
        var out: [Entry] = []
        func post(_ d: String, _ t: String, _ tag: String, dr: [(String, Double)], cr: [(String, Double)]) {
            let debit = dr.filter { abs($0.1) > 0.004 }
            let credit = cr.filter { abs($0.1) > 0.004 }
            guard !debit.isEmpty || !credit.isEmpty else { return }
            out.append(Entry(id: "p" + String(out.count),
                             d: d, t: t, tag: tag,
                             dr: debit.map { Line(account: $0.0, amount: rd($0.1)) },
                             cr: credit.map { Line(account: $0.0, amount: rd($0.1)) }))
        }

        // what the mess started with, and what the last close carried in
        if doc.cash0 != 0 {
            post("", "رصيد افتتاحي", "open", dr: [(cash, doc.cash0)], cr: [(equity, doc.cash0)])
        }
        if doc.carried != 0 {
            post("", "المرحّل من الشهر اللي فات", "carry",
                 dr: [(cash, doc.carried)], cr: [(equity, doc.carried)])
        }

        // the goods the mess already had at the opening
        for o in doc.opening where !o.n.isEmpty && o.q != 0 {
            let value = rd(o.q * o.uv)
            guard value != 0 else { continue }
            post(o.d, "بضاعة أول المدة " + o.n, "ost",
                 dr: [(stock, value)], cr: [(equity, value)])
        }

        // a purchase: the goods came in, and the drawer paid what was paid
        for b in doc.buys where !b.item.isEmpty {
            let paid = max(0, b.paid)
            let owed = max(0, b.total - paid)
            // an incidental and a cylinder are not the shelf: each has its own account, and posting
            // them as بضاعة would put money on a shelf that never held them
            let to = b.k == "m" ? misc : (b.k == "gas" ? gas : stock)
            post(b.d, (b.k == "m" ? "نثريات " : b.k == "gas" ? "أنبوبة " : "مشتريات ") + b.item, "buy",
                 dr: [(to, rd(paid + owed))],
                 cr: [(cash, rd(paid))] + (owed > 0.004 ? [(supplierPrefix + b.who, rd(owed))] : []))
        }

        // money out to a man's hand, and what comes back
        for c in doc.custodies where !c.who.isEmpty {
            switch c.kind {
            case "adv", "oadv":
                post(c.d, "عهدة " + c.who, "cuout",
                     dr: [(custodyPrefix + c.who, c.amount)], cr: [(cash, c.amount)])
            case "ret":
                post(c.d, "رجوع عهدة " + c.who, "cuin",
                     dr: [(cash, c.amount)], cr: [(custodyPrefix + c.who, c.amount)])
            default:
                break
            }
        }

        // a payment in, a spend out
        for p in doc.pays {
            post(p.d, p.why.isEmpty ? "دفعة من " + p.officer : p.why, "pay",
                 dr: [(cash, p.amount)], cr: [(officerPrefix + p.officer, p.amount)])
        }
        for s in doc.spends {
            let to = s.k == "settle" ? officerPrefix + s.who : supplierPrefix + s.who
            post(s.d, s.why.isEmpty ? "مصروف " + s.who : s.why, "spend",
                 dr: [(to, s.amount)], cr: [(cash, s.amount)])
        }

        // an opening shortage: money that was never in the box, owed by the man it stands against
        for s in doc.shortages {
            let amount = s.total
            guard amount > 0.004 else { continue }
            post("", "عجز " + s.from, "short",
                 dr: [("زيادة:" + s.from, amount)], cr: [(cash, amount)])
        }

        // the fee money the drawer is holding for the men
        for d in doc.deposits where d.cash {
            post(d.d, "أساسي " + d.officer, "dep",
                 dr: [(cash, d.amount)], cr: [(officerPrefix + d.officer, d.amount)])
        }

        // ── the shelf ────────────────────────────────────────────────────────────────────────
        // what was on it at the opening, and what the purchases put there, are already posted as
        // بضاعة. What it gave up — meals, waste, counts — is posted as one figure: the difference
        // between what came in and what the shelf still holds, read from the same engine every
        // screen reads. Splitting it per meal means copying the FIFO costing, and two costings of
        // the same shelf is how the two sides start disagreeing again.
        let openingStock = doc.opening.reduce(0.0) { $0 + $1.q * $1.uv }
        let boughtStock = doc.buys
            .filter { !$0.item.isEmpty && $0.k != "gas" && $0.k != "m" }
            .reduce(0.0) { $0 + $1.total }
        let heldStock = StockEngine.storeLines(doc).totalValue
        let leftTheShelf = rd(openingStock + boughtStock - heldStock)
        if abs(leftTheShelf) > 0.004 {
            post("", "اللي طلع من المخزون", "stockout",
                 dr: [("ضباط", leftTheShelf)], cr: [(stock, leftTheShelf)])
        }

        // النثريات: bought in, and what was used of them. The used figure is the engine's own
        // (`miscUsed`), so the account that is left is the remaining value the screen prints.
        let usedMisc = BalanceEngine.miscUsed(doc)
        if abs(usedMisc) > 0.004 {
            post("", "المستهلك من النثريات", "miscout",
                 dr: [("ضباط", usedMisc)], cr: [(misc, usedMisc)])
        }

        // غاز: what the cylinders were worth at the opening, what was bought, less what they still
        // hold — the same figure غاز الأنبوبة shows.
        let boughtGas = doc.buys.filter { $0.k == "gas" }.reduce(0.0) { $0 + $1.total }
        let openingGas = doc.oldGas.reduce(0.0) { $0 + $1.qty * $1.unitValue }
        let heldGas = BalanceEngine.gasBalance(doc)
        let usedGas = rd(boughtGas + openingGas - heldGas)
        if abs(usedGas) > 0.004 {
            post("", "الغاز المستهلك", "gasout",
                 dr: [("ضباط", usedGas)], cr: [(gas, usedGas)])
        }
        return out
    }

    /// What the derived journal says is in the drawer.
    static func postedCash(_ doc: BattalionData) -> Double {
        var total = 0.0
        for e in posted(doc) {
            for line in e.dr where line.account == cash { total += line.amount }
            for line in e.cr where line.account == cash { total -= line.amount }
        }
        return rd(total)
    }

    /// Every entry the journal makes balances: what is debited is what is credited.
    static func unbalanced(_ entries: [Entry]) -> [Entry] {
        entries.filter { e in
            let dr = rd(e.dr.reduce(0.0) { $0 + $1.amount })
            let cr = rd(e.cr.reduce(0.0) { $0 + $1.amount })
            return abs(dr - cr) > 0.011
        }
    }
}
