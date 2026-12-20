import Foundation

/// One line of the cash ledger (دفتر الخزنة).
struct LedgerRow {
    var d: String
    var t: String
    var i: Double
    var o: Double
    var k: Int
    var at: Double?
    var sg: String
    var bal: Double = 0
}

struct DayLines {
    let rows: [LedgerRow]
    let inn: Double
    let out: Double
    let net: Double
}

/// Port of the web app's cash side: ledgerRows(), cash() and dayLines() from
/// index.html. Same inputs, same arithmetic, same rounding.
enum FinanceEngine {

    static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    static func officerName(_ doc: BattalionData, _ id: String) -> String {
        if let o = doc.officers.first(where: { $0.id == id }) { return o.name }
        // a man who left keeps his name on his settle record, so his rows still print a name instead
        // of a bare figure
        return doc.settles.last(where: { $0.officer == id })?.name ?? ""
    }

    // MARK: officer deposits

    /// Who a payment names, in order: the name written on the row, the roll, then a plain label.
    /// A payment outlives the officer's row, so the row's own name is what keeps a line readable
    /// after he leaves — never an empty space before the figure.
    static func payName(_ doc: BattalionData, _ payment: Payment) -> String {
        if !payment.officerName.isEmpty { return payment.officerName }
        let name = officerName(doc, payment.officer)
        return name.isEmpty ? "ضابط مش في القايمة" : name
    }

    static func required(_ doc: BattalionData, _ o: Officer) -> Double {
        let raw: Double
        if let req = o.req { raw = max(0, req) } else { raw = max(0, doc.fee) }
        return raw > 0 ? rd(raw) : 0
    }

    /// What he actually paid of his أساسي. The money is the deposit rows — that is what the drawer
    /// holds and what الخزنة، الحساب، الكشف and التصفية all read. A document written before those
    /// rows existed carries the same figure in his own `dep`, so that is the fallback; a missing
    /// record on both is nothing paid, never the asked figure.
    static func feePaid(_ doc: BattalionData, _ o: Officer) -> Double {
        let rows = depositSum(doc, o.id, cashOnly: false, unfolded: true)
        if rows > 0.005 { return rd(rows) }
        return max(0, o.dep ?? 0)
    }

    static func depositOf(_ doc: BattalionData, _ o: Officer) -> Double {
        feePaid(doc, o)
    }

    static func depositSum(_ doc: BattalionData, _ id: String, cashOnly: Bool, unfolded: Bool) -> Double {
        let t = doc.deposits
            .filter { $0.officer == id }
            .filter { !cashOnly || $0.cash }
            .filter { !unfolded || !$0.folded }
            .reduce(0.0) { $0 + max(0, $1.amount) }
        return rd(t)
    }

    static func depositFolded(_ doc: BattalionData, _ o: Officer) -> Double {
        min(depositOf(doc, o), depositSum(doc, o.id, cashOnly: true, unfolded: true))
    }

    /// The drawer holds what the officers have paid in, read from the document's rows and not from the
    /// roll. A man who has left keeps his rows in the drawer because the money really did come in, and
    /// his departure settlement is the row that took it out: reading the roll made his fee leave the
    /// box a second time, on top of the payout, so paying a settle moved the drawer by the net plus the
    /// whole fee.
    static func depositsCash(_ doc: BattalionData) -> Double {
        doc.officers.reduce(0.0) { $0 + depositFolded(doc, $1) } + depositsOfDeparted(doc)
    }

    /// The men with fee money in the drawer who are no longer on the roll, in the order the rows
    /// appear. A man who left has deposit rows, so there is no `dep` fallback to cap against: the rows
    /// are the figure.
    static func departedDepositIDs(_ doc: BattalionData) -> [String] {
        let onRoll = Set(doc.officers.map { $0.id })
        var ids: [String] = []
        for row in doc.deposits where row.cash && !row.folded && row.amount > 0.005 {
            if onRoll.contains(row.officer) || ids.contains(row.officer) { continue }
            ids.append(row.officer)
        }
        return ids
    }

    /// The fee money the drawer still holds for those men.
    static func depositsOfDeparted(_ doc: BattalionData) -> Double {
        rd(departedDepositIDs(doc).reduce(0.0) {
            $0 + depositSum(doc, $1, cashOnly: true, unfolded: true)
        })
    }

    /// The fee money that is still a source: the drawer keeps every pound that came in
    /// (depositsCash), but a fee the officer's settle has already discharged is not income any more —
    /// his meals ate it and the settle paid out what was left. The two figures differ by exactly the
    /// fees of the men whose settles were paid, which is the gap this used to leave on the card.
    /// What he took back when his settle was paid: the mess paid him the net because his أساسي was
    /// more than he consumed. It is money out of the drawer on his account, so it is a line of its own
    /// — without it every column stops short of the total by the payout.
    static func settleTakenBack(_ doc: BattalionData, officerID: String) -> Double {
        guard let s = doc.settles.last(where: { $0.officer == officerID && $0.paid }),
              s.net < -0.005 else { return 0 }
        return rd(-s.net)
    }

    /// Every pound the drawer is holding as أساسي, whether its man is on the roll or settled out of
    /// it. His rule: no pound appears or disappears when an officer leaves. Dropping a settled man's
    /// fee here took it off both sides of the card while the money was still in the box; side A
    /// carries «أساسي ضابط مشي — اتصرف في حسابه» for where his went, so the line and the source stand
    /// against each other and a settle moves neither total.
    static func depositsStanding(_ doc: BattalionData) -> Double { depositsCash(doc) }

    // MARK: meals

    static func portions(_ m: Meal) -> Double {
        Double(m.eaters.count) + (m.guest?.n ?? 0)
    }

    /// Delegates to the one rule in MealEngine: the food cost split over everyone who ate in
    /// whole piastres, with the odd piastres on the last one (MealEngine.split).
    static func perHead(_ m: Meal) -> Double { MealEngine.perPortion(m) }

    /// What one meal's cash guests put in the drawer. A guest at an ordinary meal pays through the
    /// meal's own split; a guest at a subsidised meal pays his own share of it, and `guestCost` is
    /// zero for those, so that money only comes from `guestCashShare`. One expression, used by the
    /// drawer total, the ledger row and the line printed under the meal, so the three cannot drift.
    static func guestCash(_ m: Meal) -> Double {
        MealEngine.guestCost(m) + MealEngine.guestCashShare(m)
    }

    static func guestCash(_ doc: BattalionData) -> Double {
        doc.meals
            .filter { $0.guest?.mode == "c" }
            .reduce(0.0) { $0 + guestCash($1) }
    }

    // MARK: shortages

    static func shortagePayments(_ doc: BattalionData) -> [(who: String, amount: Double, per: Double)] {
        doc.shortages.flatMap { s in
            s.pays.map { (who: s.from, amount: $0.amount, per: $0.per) }
        }
    }

    static func shortageIn(_ doc: BattalionData) -> Double {
        shortagePayments(doc).filter { $0.per == doc.per }.reduce(0.0) { $0 + $1.amount }
    }

    // MARK: cash

    /// The drawer is moved only by movements that have an owner: a payment, a deposit, a
    /// purchase, a custody, a shortage, a gas or incidental figure. A free movement in or out
    /// of the box with nothing behind it is not money the books can account for, so nothing
    /// here reads one. A document written by an older build can still carry rows under `mv`;
    /// they stay in the document and count for nothing.
    static func cash(_ doc: BattalionData) -> Double {
        let paidBuys = doc.buys
            .filter { $0.per == doc.per && $0.cu.isEmpty }
            .reduce(0.0) { $0 + $1.paid }
        let adv = doc.custodies
            .filter { $0.kind == "adv" && $0.per == doc.per }
            .reduce(0.0) { $0 + $1.amount }
        let ret = doc.custodies
            .filter { $0.kind == "ret" && $0.per == doc.per }
            .reduce(0.0) { $0 + $1.amount }
        let spends = doc.spends.filter { $0.per == doc.per }.reduce(0.0) { $0 + $1.amount }
        let pays = doc.pays.reduce(0.0) { $0 + $1.amount }

        return doc.cash0
            + guestCash(doc)
            + depositsCash(doc)
            + pays
            - paidBuys
            - adv
            + ret
            - spends
            + shortageIn(doc)
    }

    // MARK: ledger

    static func ledgerRows(_ doc: BattalionData, today: String) -> [LedgerRow] {
        let per = doc.per
        let dates = doc.meals.map { $0.date }.filter { !$0.isEmpty }.sorted()
        let perFrom = !doc.perStart.isEmpty ? doc.perStart : (dates.first ?? today)

        var rows: [LedgerRow] = []
        rows.append(LedgerRow(d: perFrom, t: "رصيد افتتاحي (مرحّل)", i: doc.cash0, o: 0, k: -1, at: nil, sg: ""))

        for p in doc.pays {
            // a settlement carries its own reason, which already names him; an ordinary receipt
            // says who paid and who took the money
            var t = p.why.isEmpty ? "دفعة من " + payName(doc, p) : p.why
            if p.why.isEmpty && !p.receivedBy.isEmpty && p.receivedBy != "الخزنة" {
                t += " — استلمها " + p.receivedBy
            }
            rows.append(LedgerRow(d: p.d, t: t, i: p.amount, o: 0, k: 1, at: p.at, sg: ""))
        }

        // The book shows the deposits the drawer actually holds: only officers still on the
        // books, and only up to what each man's own record says he paid — the same cap the cash
        // figure applies. An officer who has left keeps his rows in the document, so without the
        // membership check the book would go on showing his deposit after the cash figure let it
        // go, and the drawer alarm would report the difference as a fault.
        // Every fee the drawer holds gets its line, including the men who have left: their rows are
        // money that came in, the payout is the row that took it out, and the book has to explain the
        // box or the drawer alarm reports the difference as a fault. Their name comes from the settle
        // record, since they are not on the roll to be asked.
        var feeMen: [(id: String, name: String, cap: Double)] = doc.officers.map {
            (id: $0.id, name: $0.name, cap: depositFolded(doc, $0))
        }
        for id in departedDepositIDs(doc) {
            let name = officerName(doc, id)
            feeMen.append((id: id, name: name.isEmpty ? "ضابط مشي" : name,
                           cap: depositSum(doc, id, cashOnly: true, unfolded: true)))
        }
        for man in feeMen {
            var left = man.cap
            if left <= 0 { continue }
            for r in doc.deposits where r.officer == man.id && r.cash && !r.folded && r.amount > 0 {
                if left <= 0 { break }
                let amount = min(max(0, r.amount), left)
                left -= amount
                let label = r.kind == "top" ? "تكملة أساسي الميس: " : "أساسي الميس دخل الخزنة: "
                rows.append(LedgerRow(d: r.d.isEmpty ? perFrom : r.d,
                                      t: label + man.name,
                                      i: amount, o: 0, k: 1, at: r.at, sg: ""))
            }
        }

        for m in doc.meals where m.guest?.mode == "c" {
            let g = m.guest
            let who = (g?.who ?? "").isEmpty ? " (\(FinanceEngine.rd(g?.n ?? 0)))" : ": " + (g?.who ?? "")
            rows.append(LedgerRow(d: m.date, t: "كاش ضيف" + who + " — " + m.name,
                                  i: FinanceEngine.rd(guestCash(m)), o: 0, k: 1, at: m.at, sg: ""))
        }

        for x in doc.custodies where x.per == per && (x.kind == "adv" || x.kind == "ret") {
            if x.kind == "adv" {
                rows.append(LedgerRow(d: x.d, t: "عهدة لـ " + x.who, i: 0, o: x.amount, k: 2, at: x.at, sg: x.sg))
            } else {
                rows.append(LedgerRow(d: x.d, t: "رجوع عهدة من " + x.who, i: x.amount, o: 0, k: 1, at: x.at, sg: x.sg))
            }
        }

        for b in doc.buys where b.per == per && b.cu.isEmpty && b.paid > 0 {
            let who = b.who.isEmpty ? "" : " (" + b.who + ")"
            rows.append(LedgerRow(d: b.d, t: "مشتريات " + b.item + who, i: 0, o: b.paid, k: 2, at: b.at, sg: ""))
        }

        for s in doc.spends where s.per == per {
            let t = s.why.isEmpty ? "سداد لـ " + s.who : s.why
            rows.append(LedgerRow(d: s.d, t: t, i: 0, o: s.amount, k: 2, at: s.at, sg: ""))
        }

        for c in shortagePayments(doc) where c.per == per {
            // the source is a shortage's own payments and carries no day and no instant, so the row
            // has neither: DailyCloseView prints no time line for it rather than a placeholder
            rows.append(LedgerRow(d: "", t: "تحصيل عجز استلام من " + c.who, i: c.amount, o: 0, k: 1, at: nil, sg: ""))
        }

        let first = rows.removeFirst()
        rows.sort { a, b in
            let da = a.d.isEmpty ? "9999" : a.d
            let db = b.d.isEmpty ? "9999" : b.d
            if da == db { return a.k < b.k }
            return da < db
        }
        rows.insert(first, at: 0)

        var bal = 0.0
        for idx in rows.indices {
            bal += rows[idx].i - rows[idx].o
            rows[idx].bal = bal
        }
        return rows
    }

    static func dayLines(_ doc: BattalionData, today: String, day: String, noSigned: Bool = false) -> DayLines {
        let rows = ledgerRows(doc, today: today).filter { r in
            r.k >= 0 && r.d == day && !(noSigned && r.sg == day)
        }
        let inn = rd(rows.reduce(0.0) { $0 + $1.i })
        let out = rd(rows.reduce(0.0) { $0 + $1.o })
        return DayLines(rows: rows, inn: inn, out: out, net: rd(inn - out))
    }
}
