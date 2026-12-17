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

    private enum K: String, CodingKey {
        case id, o, n, net, feePaid, feeProrated, at, paid, d, why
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
    }

    /// «اتدفع» or «لسه», the two states the officer's row shows.
    var stateText: String { paid ? "اتدفع ✓" : "لسه" }
    var amountText: String {
        if net > 0.005 { return "يدفع " + Theme.number(net) }
        if net < -0.005 { return "ياخد " + Theme.number(-net) }
        return "خالص"
    }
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
    static func movementID(_ settleID: String) -> String { "settle:" + settleID }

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
        let deps = (raw["deps"] as? [[String: Any]] ?? []).filter { text($0, "o") == officer }
        let cashSum = deps.filter { cashFlag($0) && !foldedFlag($0) }
            .reduce(0.0) { $0 + max(0, number($1, "a")) }
        guard cashSum > 0.005 else { return 0 }
        var fee = deps.filter { !foldedFlag($0) }.reduce(0.0) { $0 + max(0, number($1, "a")) }
        if fee <= 0.005 {
            let officers = raw["officers"] as? [[String: Any]] ?? []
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
    static func recorded(_ raw: [String: Any], row: [String: Any]) -> [String: Any] {
        var out = raw
        var rows = out[storeKey] as? [[String: Any]] ?? []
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
    static func markedPaid(_ raw: [String: Any], settleID: String) -> [String: Any]? {
        var out = raw
        var rows = out[storeKey] as? [[String: Any]] ?? []
        guard let index = rows.firstIndex(where: { text($0, "id") == settleID }) else { return nil }
        let row = rows[index]
        let movement = movementID(settleID)
        let net = number(row, "net")
        let name = text(row, "n")
        let day = text(row, "d")
        let why = text(row, "why")

        if net > 0.005 {
            var pays = out["pays"] as? [[String: Any]] ?? []
            if !pays.contains(where: { text($0, "id") == movement }) {
                pays.append(paymentRow(officerID: text(row, "o"), name: name, amount: net,
                                       date: day, receivedBy: "الخزنة", why: why, id: movement))
                out["pays"] = pays
            }
        } else if net < -0.005 {
            var spends = out["sp"] as? [[String: Any]] ?? []
            if !spends.contains(where: { text($0, "id") == movement }) {
                spends.append(settleOutRow(name: name, amount: -net, date: day,
                                           period: number(out, "per"), why: why, id: movement))
                out["sp"] = spends
            }
        }
        rows[index]["paid"] = true
        rows[index]["mv"] = movement
        out[storeKey] = rows

        // his fee stops being his money the moment the settle is paid: what he consumed is the mess's
        // and what was left he took with him. His deposit rows are folded, and what they held moves
        // into the drawer's own base so the cash figure does not move by it — the same thing a month
        // close does, for the same reason. With nothing of his left in the drawer to explain, he can
        // come off the roll and deleting him moves no pound.
        let officer = text(row, "o")
        let held = feeInDrawer(out, officer: officer)
        if held > 0.005 {
            if var deps = out["deps"] as? [[String: Any]] {
                for i in deps.indices
                where text(deps[i], "o") == officer && cashFlag(deps[i]) && !foldedFlag(deps[i]) {
                    deps[i]["folded"] = true
                }
                out["deps"] = deps
            }
            out["cash0"] = number(out, "cash0") + held
        }
        return out
    }

    /// The document with an unpaid settle taken off it, and nothing else touched. Recording one on
    /// the wrong man used to leave «المبلغ اتحرك» as its only exit, which declares a movement that
    /// never happened. A paid settle cannot be cancelled here: its money already moved.
    static func cancelled(_ raw: [String: Any], settleID: String) -> [String: Any]? {
        var out = raw
        var rows = out[storeKey] as? [[String: Any]] ?? []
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
