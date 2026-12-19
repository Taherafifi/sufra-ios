import Foundation

/// تصفية مسجّلة: the settle as the document keeps it, with the one thing the screen could not say
/// before — whether the money actually moved.
///
/// A settle is recorded when the sheet is confirmed, and it says «لسه» until he answers that the
/// money moved. Recording it moves nothing: the till is only touched on the answer. The amount is
/// the net the sheet showed, signed the way the sheet means it: positive he pays, negative he takes.
struct SettleRecord: Decodable, Identifiable {
    let id: String
    let officer: String
    let name: String
    /// the sheet's net: positive he pays, negative the mess pays him
    let net: Double
    let feePaid: Double
    let feeProrated: Double
    let at: Double?
    /// the money moved, or it is still «لسه»
    let paid: Bool
    /// the day the money moved, or the day the settle was recorded while it has not
    let d: String
    /// why the money moved, printed on the movement and in the log
    let why: String
    /// His officer row as it was when «اتدفع» took him off the roll: the way back from a press by
    /// mistake, and what lets his account still be read after he has left.
    let snapshot: Officer?

    private enum K: String, CodingKey {
        case id, o, n, net, feePaid, feeProrated, at, paid, d, why, row
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        id = (try? c.decodeIfPresent(String.self, forKey: .id)) ?? ""
        officer = (try? c.decodeIfPresent(String.self, forKey: .o)) ?? ""
        name = (try? c.decodeIfPresent(String.self, forKey: .n)) ?? ""
        net = (try? c.decodeIfPresent(Double.self, forKey: .net)) ?? 0
        feePaid = (try? c.decodeIfPresent(Double.self, forKey: .feePaid)) ?? 0
        feeProrated = (try? c.decodeIfPresent(Double.self, forKey: .feeProrated)) ?? 0
        at = try? c.decodeIfPresent(Double.self, forKey: .at)
        paid = (try? c.decodeIfPresent(Bool.self, forKey: .paid)) ?? false
        d = (try? c.decodeIfPresent(String.self, forKey: .d)) ?? ""
        why = (try? c.decodeIfPresent(String.self, forKey: .why)) ?? ""
        snapshot = try? c.decodeIfPresent(Officer.self, forKey: .row)
    }

    /// «اتدفع» or «لسه», the two states the officer's row shows.
    var stateText: String { paid ? "اتدفع ✓" : "لسه" }
    var amountText: String { SettleEngine.amountText(net) }
}

extension SettleEngine {

    /// Where the settle rows live on the document.
    static let storeKey = "settle"

    /// The record written when the sheet is confirmed. `paid` starts false: the amount is on the
    /// record from the first moment, and the money has not moved yet.
    static func record(_ line: SettleLine, date: String, why: String,
                       id: String = UUID().uuidString,
                       at millis: Double = (Date().timeIntervalSince1970 * 1000).rounded())
        -> [String: Any] {
        ["id": id,
         "o": line.officerID,
         "n": line.name,
         "net": rd(line.net),
         "feePaid": rd(line.feePaid),
         "feeProrated": rd(line.feeProrated),
         "at": millis,
         "paid": false,
         "d": date,
         "why": why]
    }

    /// The movement's own id: one movement per settle, whatever the button does. This is the guard
    /// that makes a second press harmless even if the screen's own check were bypassed.
    static func movementID(_ settleID: String) -> String { movementPrefix + settleID }

    /// The prefix every settle movement carries, so any list can tell one from a payment a man handed
    /// over without knowing which settle wrote it.
    static let movementPrefix = "settle:"
    /// «يدفع 653.85» / «ياخد 400» / «خالص»: any figure, signed the way the sheet means it.
    static func amountText(_ net: Double) -> String {
        if net > 0.005 { return "يدفع " + Theme.number(net) }
        if net < -0.005 { return "ياخد " + Theme.number(-net) }
        return "خالص"
    }

    /// The movement's own sentence plus what the caller has to say about the figure it carries. This
    /// is the one place the reason is written down, so the money can still be explained after the
    /// screen that paid it is gone.
    static func movementWhy(_ why: String, note: String?) -> String {
        guard let note, !note.trimmingCharacters(in: .whitespaces).isEmpty else { return why }
        return why.isEmpty ? note : why + " — " + note
    }

    /// The sentence printed beside a settle that is paid at the figure it was recorded at because
    /// the man is no longer on the roster: the figure's day, and why the account cannot be
    /// recomputed. The same words go on the row and on the movement.
    static func offRosterNote(_ s: SettleRecord) -> String {
        "رقم التصفية المسجل يوم " + HomeEngine.dayLabel(s.d)
            + "، والحساب مش قابل لإعادة الحساب لأن " + s.name + " مش على الجدول"
    }

    /// The figure a screen prints for a settle. An unpaid one follows the numbers: the record holds
    /// what the sheet said the day it was recorded, and the roster can move after that — a joiner
    /// re-spreads the pools, a meal lands on him, a payment comes in. A paid one never moves again,
    /// because the money moved at the figure it was paid at. Recomputed on read rather than on every
    /// write that can move a net: those writes are meals, gas, waste, joins, openings and payments,
    /// and a hook on each of them is one missed door away from a stale row, while this reads the same
    /// engine every other screen reads.
    static func shownNet(_ doc: BattalionData, _ s: SettleRecord) -> Double {
        guard !s.paid, let live = liveNet(doc, officerID: s.officer) else { return s.net }
        return live
    }

    /// What the sheet would say today: his standing, which is what he consumed less what he paid,
    /// less the أساسي he paid — the same figure `SettleLine.net` is made of, worked out once in the
    /// accounts engine. Nil once he is off the roll, because there is no account left to compare
    /// against.
    static func liveNet(_ doc: BattalionData, officerID: String) -> Double? {
        guard let row = BalanceEngine.accounts(doc).rows.first(where: { $0.officerID == officerID })
        else { return nil }
        return rd(row.standing)
    }

    /// Why a paid settle cannot be undone, or nil when it can. The money moved and he left the roll,
    /// so the way back is the record's own copy of his row — and only until the month closes.
    static func restoreProblem(_ raw: [String: Any], settleID: String) -> String? {
        guard let s = DocRows.read(raw, storeKey).rows
            .first(where: { text($0, "id") == settleID }) else {
            return "مفيش تصفية بالرقم ده."
        }
        if let closed = MonthCloseEngine.closedMonth(raw), closed.at > number(s, "at") {
            return "الشهر اتقفل بعد التصفية دي، فمفيش رجوع بعد القفل. اللي حصل اتقفل في الدفاتر."
        }
        if DocRows.read(raw, "officers").rows.contains(where: { text($0, "id") == text(s, "o") }) {
            return "هو على القايمة أصلاً."
        }
        guard s["row"] is [String: Any] else {
            return "مفيش نسخة محفوظة من بياناته، فمش هقدر أرجّعه زي ما كان."
        }
        return nil
    }

    /// The row a restored settle's movement keeps. The money is real, so the ledger keeps it, under an
    /// id that says where it came from instead of one the settle owns.
    static let restorePrefix = "restore:"

    /// Putting him back: his row returns to the roll as it was and the settle record goes. The money
    /// that moved stays where it is — «رجّعه» undoes the settle, not the cash. What he handed over
    /// becomes an ordinary payment on his account, so he reads what he still owes after it; what the
    /// mess paid out to him comes off his أساسي, because the deposit rows are the record of the fee the
    /// drawer is holding for him. Deleting the movement instead put money back in the book that had
    /// already left the box, and charged him again for what he had paid.
    static func restored(_ raw: [String: Any], settleID: String) -> [String: Any]? {
        guard restoreProblem(raw, settleID: settleID) == nil else { return nil }
        var out = raw
        // every list this writes, and the deposits it reads to work the fee out, has to be readable
        // whole: a write over a list with an entry nobody can read drops that entry (item 77ب)
        guard let lists = writableLists(out) else { return nil }
        var rows = lists[storeKey] ?? []
        guard let index = rows.firstIndex(where: { text($0, "id") == settleID }),
              var snapshot = rows[index]["row"] as? [String: Any] else { return nil }
        let record = rows[index]
        let movement = movementID(settleID)
        let officer = text(record, "o")
        let net = number(record, "net")
        if net > 0.005 {
            var pays = lists["pays"] ?? []
            for i in pays.indices where text(pays[i], "id") == movement {
                pays[i]["id"] = restorePrefix + settleID
            }
            out["pays"] = pays
        } else if net < -0.005 {
            let taken = feeAfterPayout(lists["deps"] ?? [], officer: officer,
                                       amount: rd(-net))
            out["deps"] = taken.rows
            var spends = lists["sp"] ?? []
            if taken.left > 0.005 {
                // his أساسي could not cover what he took: the rest is a payout the drawer really made,
                // under an id that says where it came from instead of one the settle owns
                for i in spends.indices where text(spends[i], "id") == movement {
                    spends[i]["a"] = taken.left
                    spends[i]["id"] = restorePrefix + settleID
                }
                // …and it is money on him now. Nothing else charges it: his fee could not cover it,
                // and his carried balance still reads as if the drawer had never handed it over, so
                // without the row a second settle pays him the same pounds again.
                var dues = out["odue"] as? [[String: Any]] ?? []
                dues.append(["o": officer, "a": rd(taken.left), "d": DayText.today(),
                             "note": "رجوع تصفية: اللي خده فوق أساسيه"])
                out["odue"] = dues
            } else {
                spends.removeAll { text($0, "id") == movement }
            }
            out["sp"] = spends
            // his deposit rows are the record of his fee now. The officer's own `dep` is the figure a
            // document with no rows falls back to, and the drain above leaves the rows at zero — so
            // left on the snapshot it read the whole fee as paid again the moment they emptied, and
            // he came back owing nothing after taking his fee out.
            snapshot.removeValue(forKey: "dep")
        }
        var roll = lists["officers"] ?? []
        roll.append(snapshot)
        out["officers"] = roll
        rows.remove(at: index)
        out[storeKey] = rows
        return out
    }

    /// The lists a settle writes, read whole, or nil when one of them holds an entry nobody can read.
    ///
    /// A settle moves money between these five lists, and a write that cannot read one of them whole
    /// would put back only the rows it could read — the entry that could not be read disappears with
    /// the money it stood for (item 77ب).
    static func writableLists(_ raw: [String: Any]) -> [String: [[String: Any]]]? {
        let keys = [storeKey, "pays", "sp", "officers", "deps"]
        var out: [String: [[String: Any]]] = [:]
        for key in keys {
            guard let rows = DocRows.writable(raw[key]) else { return nil }
            out[key] = rows
        }
        return out
    }

    /// The sentence the screen shows when a settle cannot be written because of such a row.
    static let unreadableRowsNote =
        "قايمة من اللي التصفية بتكتب فيها فيها سطر مش مقروء، فمش هكتب فوقها. شوف السطر الغريب الأول."

    /// His fee deposits less what the mess paid him, oldest row first, and whatever the rows could not
    /// cover. Reading the box as if it still held the whole fee would print money that has gone out.
    private static func feeAfterPayout(_ deps: [[String: Any]], officer: String, amount: Double)
        -> (rows: [[String: Any]], left: Double) {
        var left = amount
        var out = deps
        for i in out.indices where text(out[i], "o") == officer {
            guard left > 0.005 else { break }
            // A folded row is a month that has closed: its figure is the record of what he paid then,
            // and the money is already inside the carried balance. Taking the payout out of it
            // rewrote a closed month's row and left the row this period could actually charge
            // untouched — the man was restored with his fee still reading as paid.
            guard !foldedFlag(out[i]) else { continue }
            let have = max(0, number(out[i], "a"))
            guard have > 0.005 else { continue }
            let take = min(have, left)
            out[i]["a"] = rd(have - take)
            left = rd(left - take)
        }
        return (out, left)
    }

    /// What the log says about a restore. The settle is cancelled, and where the money went is said in
    /// the same line: «رجعوا زي ما كانوا» is false in both directions, because the cash did move.
    static func restoreNote(_ s: SettleRecord) -> String {
        let head = "رجوع " + s.name + " للضباط — التصفية اتلغت"
        if s.net > 0.005 {
            return head + "، و" + Theme.number(s.net) + " جنيه اللي دفعهم فضلوا مسجلين دفعة على حسابه"
        }
        if s.net < -0.005 {
            return head + "، و" + Theme.number(-s.net) + " جنيه اللي خدهم اتخصموا من أساسيه"
        }
        return head + "، ومفيش فلوس كانت اتحركت"
    }

    /// The sentence the sheet shows when the account moved after the settle was recorded. He pays
    /// what he owes at the moment of payment, so the difference is said before the press. The recorded
    /// figure is already printed above it, so this names only what changed and which figure moves.
    static func movedNote(_ doc: BattalionData, _ s: SettleRecord) -> String? {
        guard !s.paid, let live = liveNet(doc, officerID: s.officer) else { return nil }
        let delta = rd(live - s.net)
        guard abs(delta) > 0.005 else { return nil }
        return "الأرقام اتغيّرت بعد ما اتسجلت — الفرق " + NumberText.plain(abs(delta))
            + (delta > 0 ? " عليه" : " ليه") + "، والدفع بالرقم اللي فوق."
    }

    /// Why a write about his account is refused once his settle is paid. The settle took his account
    /// to zero and moved the money; a meal or a payment recorded after that charges or collects for an
    /// account that is closed, so the till moves and his row stays at zero.
    static func settledProblem(_ doc: BattalionData, officerID: String) -> String? {
        guard closedByPaidSettle(doc, officerID: officerID),
              let o = doc.officers.first(where: { $0.id == officerID }) else { return nil }
        return o.name + " اتصفّى وحسابه اتقفل، والفلوس اتحركت وقت التصفية. أي أكل أو دفعة تتسجل باسمه "
            + "دلوقتي بتتحسب على حساب مقفول: الخزنة بتتحرك وحسابه بيفضل صفر. "
            + "لو لسه فيه حاجة: اقفل الشهر الأول، أو الغِ التصفية وهي «لسه» وسجّلها تاني بعد آخر حركة."
    }


    private static func cashFlag(_ row: [String: Any]) -> Bool {
        if let b = row["cash"] as? Bool { return b }
        if let n = row["cash"] as? NSNumber { return n.boolValue }
        return false
    }

    private static func foldedFlag(_ row: [String: Any]) -> Bool {
        if let b = row["folded"] as? Bool { return b }
        if let n = row["folded"] as? NSNumber { return n.boolValue }
        return false
    }

    /// What his deposit rows are holding in the drawer, the same figure FinanceEngine.depositFolded
    /// reads off the decoded document: his fee, capped by the cash rows that are not folded yet.
    private static func feeInDrawer(_ raw: [String: Any], officer: String) -> Double {
        let deps = DocRows.read(raw, "deps").rows.filter { text($0, "o") == officer }
        let cashSum = deps.filter { cashFlag($0) && !foldedFlag($0) }
            .reduce(0.0) { $0 + max(0, number($1, "a")) }
        guard cashSum > 0.005 else { return 0 }
        var fee = deps.filter { !foldedFlag($0) }.reduce(0.0) { $0 + max(0, number($1, "a")) }
        if fee <= 0.005 {
            let officers = DocRows.read(raw, "officers").rows
            if let o = officers.first(where: { text($0, "id") == officer }) {
                fee = max(0, number(o, "dep"))
            }
        }
        return min(fee, cashSum)
    }

    private static func flag(_ row: [String: Any]) -> Bool {
        if let b = row["paid"] as? Bool { return b }
        if let n = row["paid"] as? NSNumber { return n.boolValue }
        return false
    }

    private static func number(_ row: [String: Any], _ key: String) -> Double {
        if let d = row[key] as? Double { return d }
        if let n = row[key] as? NSNumber { return n.doubleValue }
        return 0
    }

    private static func text(_ row: [String: Any], _ key: String) -> String {
        (row[key] as? String) ?? ""
    }

    /// The document with the settle recorded. One open settle per man: a second confirmation
    /// updates the row he already has instead of stacking another one.
    static func recorded(_ raw: [String: Any], row: [String: Any]) -> [String: Any]? {
        var out = raw
        // the whole document is written, so every list it holds is read whole first: a row nobody can
        // read would be dropped by that write, and a settle is money (item 77ب). Reading only the
        // settle list left a strange row in `pays` to be lost — the test that found this is
        // SettleRecordTests.testAListWithAnEntryNobodyCanReadStopsTheSettleWrite.
        guard let lists = writableLists(out) else { return nil }
        var rows = lists[storeKey] ?? []
        let officer = text(row, "o")
        rows.removeAll { existing in
            text(existing, "o") == officer && !flag(existing)
        }
        rows.append(row)
        out[storeKey] = rows
        return out
    }

    /// The document with the settle marked paid and its movement written — once. A settle whose
    /// movement is already in the document only gets its flag set, so the same id can never move
    /// money twice. Nil when there is no such settle.
    /// Why a settle cannot be marked paid, or nil when it can.
    ///
    /// A settle whose net is zero writes no movement at all: `markedPaid` would flip it to paid
    /// while the drawer, the officer and the books all stayed exactly where they were, and the
    /// screen would say the money moved.
    static func settlePayProblem(net: Double) -> String? {
        abs(net) > 0.005
            ? nil
            : "صافي التصفية صفر، مفيش فلوس تتحرك. راجع البضاعة والنقص قبل ما تقفلها."
    }

    /// What he gets when he answers that the money moved: the document carrying the movement, or the
    /// reason it cannot be paid. One place, so the rule is tested here rather than trusted to a
    /// screen — a settle with nothing to move stays open and says why, instead of closing quietly.
    static func paidResult(_ raw: [String: Any], settleID: String, net: Double,
                           note: String?) -> (doc: [String: Any]?, problem: String?) {
        let rows = raw[storeKey] as? [[String: Any]] ?? []
        guard rows.contains(where: { text($0, "id") == settleID }) else {
            return (nil, "مفيش تصفية بالرقم ده.")
        }
        if let why = settlePayProblem(net: net) { return (nil, why) }
        guard let out = markedPaid(raw, settleID: settleID, net: net, note: note) else {
            return (nil, "مفيش تصفية بالرقم ده.")
        }
        return (out, nil)
    }

    static func markedPaid(_ raw: [String: Any], settleID: String,
                           net override: Double? = nil,
                           note: String? = nil) -> [String: Any]? {
        var out = raw
        guard let lists = writableLists(out) else { return nil }
        var rows = lists[storeKey] ?? []
        guard let index = rows.firstIndex(where: { text($0, "id") == settleID }) else { return nil }
        // an unpaid settle follows the numbers: the caller recomputes the net at the moment of
        // payment and hands it in here, so the movement and the record both carry the live figure.
        // A settle that is already paid never reaches this line, so a paid one stays frozen.
        let alreadyPaid = flag(rows[index])
        if !alreadyPaid, let override, abs(rd(override) - number(rows[index], "net")) > 0.005 {
            rows[index]["net"] = rd(override)
            out[storeKey] = rows
        }
        let row = rows[index]
        let movement = movementID(settleID)
        let net = number(row, "net")
        let name = text(row, "n")
        let day = text(row, "d")
        let why = movementWhy(text(row, "why"), note: note)

        if net > 0.005 {
            var pays = lists["pays"] ?? []
            if !pays.contains(where: { text($0, "id") == movement }) {
                pays.append(paymentRow(officerID: text(row, "o"), name: name, amount: net,
                                       date: day, receivedBy: "الخزنة", why: why, id: movement))
                out["pays"] = pays
            }
        } else if net < -0.005 {
            var spends = lists["sp"] ?? []
            if !spends.contains(where: { text($0, "id") == movement }) {
                spends.append(settleOutRow(name: name, amount: -net, date: day,
                                           period: number(out, "per"), why: why, id: movement))
                out["sp"] = spends
            }
        }
        rows[index]["paid"] = true
        rows[index]["mv"] = movement
        out[storeKey] = rows
        // «اتدفع» is him leaving: the settle took his account to zero and the money moved, so he comes
        // off الضباط and off every screen that acts on a man. His row is kept on the record itself,
        // which is what «رجّعه» puts back, and his meals, deposits, payments and statement keep his
        // name through this record.
        var roll = lists["officers"] ?? []
        if let seat = roll.firstIndex(where: { text($0, "id") == text(row, "o") }) {
            rows[index]["row"] = roll[seat]
            out[storeKey] = rows
            roll.remove(at: seat)
            out["officers"] = roll
        }
        // His deposit rows are left exactly as they are. Folding them here — and lifting the money
        // into cash0 so the cash figure would not move — made the drawer stop explaining itself: the
        // line «أساسي الميس دخل الخزنة: محمود 750» vanished from the book and «رصيد افتتاحي (مرحّل)»
        // rose by the same amount, and days already closed stopped reconciling with it. Folding is the
        // month close's job, and it does it in one place with everything else. What the card nets out
        // instead is the sources line: FinanceEngine.depositsStanding drops the fee of a man whose
        // settle was paid, because that money has left the drawer by then.
        return out
    }

    /// The document with an unpaid settle taken off it, and nothing else touched. Recording one on
    /// the wrong man used to leave «المبلغ اتحرك» as its only exit, which declares a movement that
    /// never happened. A paid settle cannot be cancelled here: its money already moved.
    static func cancelled(_ raw: [String: Any], settleID: String) -> [String: Any]? {
        var out = raw
        // the same rule as `recorded`: the document is written whole, so every list is read whole
        guard let lists = writableLists(out) else { return nil }
        var rows = lists[storeKey] ?? []
        guard let index = rows.firstIndex(where: { text($0, "id") == settleID }) else { return nil }
        guard !flag(rows[index]) else { return nil }
        rows.remove(at: index)
        out[storeKey] = rows
        return out
    }

    /// Why this officer cannot leave the mess yet, or nil when he can. His account is only closed
    /// when the settle is paid: walking away with it open leaves his balance on nobody.
    /// Whether he can come off الضباط. Money either way needs a settle that was actually paid —
    /// including the man who has no settle row at all: deleting him would take his fee out of the
    /// drawer and leave the month a book he was never settled into.
    static func leavingProblem(_ doc: BattalionData, officerID: String) -> String? {
        let money = OfficerEngine.moneyProblems(doc, officerID: officerID)
        return money.isEmpty ? nil : money.joined(separator: "\n")
    }

    /// A settle that was paid closes his account: from then on his balance and his fee are both
    /// settled, so no screen shows a man who has left still owing or still owed, and the sheet
    /// cannot be opened on him again.
    static func closedByPaidSettle(_ doc: BattalionData, officerID: String) -> Bool {
        doc.settles.contains { $0.officer == officerID && $0.paid }
    }

    /// The unsettled settles, for the month close and for the officer's own row.
    static func unpaid(_ doc: BattalionData) -> [SettleRecord] {
        doc.settles.filter { !$0.paid }
    }

    /// The settle on one officer's account, paid or not.
    static func settle(_ doc: BattalionData, officerID: String) -> SettleRecord? {
        doc.settles.last { $0.officer == officerID }
    }
}
