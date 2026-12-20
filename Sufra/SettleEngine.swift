import Foundation

/// تصفية ضابط: one officer's account closed out, on his own rule.
///
/// His words: an officer pays 750 أساسي, eats 350, and gets 400 back. So the net is what the
/// accounts charge him minus the fee he actually paid — `balance − feePaid`. A full month and
/// 17 days out of 31 both read «ياخد 400»: the days he served are not a line on this sheet.
struct SettleLine {
    let officerID: String
    let name: String
    /// what the accounts charge him: his meals, his incidentals, his gas, his carried balance
    let balance: Double
    /// أساسي الميس اللي دفعه فعلاً
    let feePaid: Double
    /// المطلوب منه
    let feeRequired: Double

    /// The figure this sheet acts on and the one the movement carries.
    var net: Double { SettleEngine.rd(balance - feePaid) }
    /// what he hands over, when he hands anything over
    var hePays: Double { net > 0.005 ? net : 0 }
    /// what the mess pays him back, when the fee he paid is more than he consumed
    var messPays: Double { net < -0.005 ? -net : 0 }

    var headline: String {
        if net > 0.005 { return "يدفع " + Theme.number(net) }
        if net < -0.005 { return "ياخد " + Theme.number(-net) }
        return "خالص"
    }
}

enum SettleEngine {

    static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// The sheet's whole answer, decided in one place so both cases can be pinned by a test.
    static func line(officerID: String, name: String, balance: Double, feePaid: Double,
                     feeRequired: Double) -> SettleLine {
        SettleLine(officerID: officerID, name: name, balance: balance,
                   feePaid: feePaid, feeRequired: feeRequired)
    }

    /// Which way the money moves when the account is settled: in when he pays what he owes, out
    /// when the fee he paid is more than he consumed.
    enum Direction {
        case incoming
        case outgoing
    }

    /// The line written on the cash movement, and on the log, saying why the money moved: he left
    /// the mess. Both directions say it, because both of them are a departure settlement.
    static func reason(name: String, direction: Direction) -> String {
        switch direction {
        case .incoming:
            return "تصفية " + name + " — سدّد حسابه وساب الميس"
        case .outgoing:
            return "تصفية " + name + " — خرج من الميس"
        }
    }

    /// The payment row written when the money actually moved: the figure the settle carries at the
    /// moment of payment (brought up to the account by `markedPaid`), the officer's name on the row so
    /// the line keeps a name after he leaves the roll, and `why` so the money record prints the reason.
    static func paymentRow(officerID: String, name: String, amount: Double, date: String,
                           receivedBy: String, why: String = "",
                           id: String = UUID().uuidString,
                           at millis: Double = (Date().timeIntervalSince1970 * 1000).rounded())
        -> [String: Any] {
        var row: [String: Any] = [
            "id": id,
            "o": officerID,
            "n": name,
            "a": rd(amount),
            "d": date,
            "at": millis
        ]
        if !why.isEmpty { row["why"] = why }
        row["r"] = receivedBy.trimmingCharacters(in: .whitespaces).isEmpty ? "الخزنة" : receivedBy
        return row
    }

    /// The cash that leaves the drawer: a spend against his own name, carrying `k: "settle"` so the
    /// books do not read it as a payment against a supplier's debt, and `why` so the till says he
    /// left the mess instead of leaving a bare «سداد لـ».
    static func settleOutRow(name: String, amount: Double, date: String, period: Double,
                             why: String, id: String = UUID().uuidString,
                             at millis: Double = (Date().timeIntervalSince1970 * 1000).rounded())
        -> [String: Any] {
        ["id": id,
         "who": name,
         "a": rd(amount),
         "d": date,
         "p": period,
         "at": millis,
         "k": "settle",
         "why": why]
    }
}
