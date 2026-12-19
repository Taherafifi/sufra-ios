import Foundation

/// رصيد البداية: the figures a battalion starts from. One place reads them, so a field that holds
/// nothing, or holds words, is refused instead of being written as zero.
enum OpeningEngine {

    struct Figure {
        /// the number the field holds, or nil when it does not hold one
        let value: Double?
        /// why it is not a number, in words the screen can show
        let problem: String?
    }

    /// The opening cash as the field holds it. Blank is not zero: a zero written over the opening
    /// cash empties the drawer on every screen that reads it, and nothing says it happened.
    static func cash(text: String) -> Figure {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else {
            return Figure(value: nil, problem: "اكتب رصيد الكاش، أو اكتب ٠ لو الخزنة فاضية.")
        }
        guard let value = number(t) else {
            return Figure(value: nil, problem: "«" + t + "» مش رقم. اكتب رصيد الكاش بالأرقام.")
        }
        return Figure(value: value, problem: nil)
    }

    /// Arabic-Indic digits, the Arabic decimal separator and the Arabic thousands separator are what
    /// the phone's own keyboard writes, so they read here too. Anything else is not a number.
    static func number(_ text: String) -> Double? {
        var out = ""
        for ch in text {
            if ch.isNumber, let digit = ch.wholeNumberValue {
                out.append(String(digit))
            } else if ch == "," || ch == "٬" || ch == " " || ch == "\u{00A0}" {
                continue
            } else if ch == "." || ch == "٫" {
                if out.contains(".") { return nil }
                out.append(".")
            } else {
                return nil
            }
        }
        guard !out.isEmpty, out != "." else { return nil }
        return Double(out)
    }

    // MARK: opening the books

    /// The words the confirmation shows before the books open: every figure that is about to be
    /// written, and that opening is final. The books used to open on one tap — the button went
    /// from «افتح الحساب» to a closed book with no way back, and nothing asked anything in between.
    static func openConfirmation(cash: Double, stock: Double, gas: Double, equity: Double) -> String {
        "هيفتح الحساب بكاش " + NumberText.plain(cash)
            + "، بضاعة " + NumberText.plain(stock)
            + "، غاز " + NumberText.plain(gas)
            + "، حق الميس " + NumberText.plain(equity)
            + " — بعد كده مفيش تعديل على أرصدة أول المدة."
    }

    /// «من صفر» is just as final, so it asks too — and says what it zeroes.
    static func openEmptyConfirmation() -> String {
        "هيفتح الحساب من صفر: كاش وبضاعة وغاز وحق الميس كلهم صفر"
            + " — بعد كده مفيش تعديل على أرصدة أول المدة."
    }

    /// The document with the books opened at those figures. `openingCash` is the drawer the cash
    /// book starts from; nil for «من صفر», which leaves the stored figure alone exactly as it did
    /// before.
    static func opened(_ doc: [String: Any], cash: Double, stock: Double, gas: Double,
                       equity: Double, at: Double, openingCash: Double?) -> [String: Any] {
        var out = doc
        var books = out["books"] as? [String: Any] ?? [:]
        books["open"] = true
        books["cash"] = cash
        books["stock"] = stock
        books["gas"] = gas
        books["equity"] = rd(equity)
        books["openedAt"] = at
        out["books"] = books
        if let openingCash { out["cash0"] = rd(openingCash) }
        return out
    }

    private static func rd(_ v: Double) -> Double { (v * 100).rounded() / 100 }

    /// The three lines «بداية الحساب» can write before the books open, each into the place the
    /// engines already read: money in a man's hands is a custody row, an opening shortage is a
    /// shortage row, and an opening debt is a supplier debt.
    ///
    /// They used to be written into `books.custody` / `books.shortage` / `books.supplier`, which no
    /// engine reads: the figure sat on the screen and in no total, and every account read the mess as
    /// if he had never written it.
    ///
    /// Nil when the line cannot be written: no name, or nothing to write.
    static func added(_ doc: [String: Any], kind: String, name: String, amount: Double,
                      today: String, period: Double,
                      id: String = UUID().uuidString) -> [String: Any]? {
        let who = name.trimmingCharacters(in: .whitespaces)
        guard !who.isEmpty, amount > 0.005 else { return nil }
        var out = doc
        switch kind {
        case "custody":
            var rows = out["cl"] as? [[String: Any]] ?? []
            rows.append(["id": "c" + String(id.prefix(8)), "k": "oadv", "who": who,
                         "a": rd(amount), "d": today, "p": period, "by": "",
                         "note": "من بداية الحساب"])
            out["cl"] = rows
        case "shortage":
            var rows = out["short"] as? [[String: Any]] ?? []
            rows.append(["from": who, "kind": "cash", "total": rd(amount), "pays": [], "got": [],
                         "reason": "", "op": true, "d": today])
            out["short"] = rows
        case "supplier":
            var rows = out["odebt"] as? [[String: Any]] ?? []
            rows.append(["who": who, "a": rd(amount), "d": today])
            out["odebt"] = rows
        default:
            return nil
        }
        return out
    }
}

extension OpeningEngine {

    /// What the confirmation says before a row of أول المدة is deleted: the row's own figures, so a
    /// press that removes money from the books is not a bare trash icon.
    static func removeStockConfirmation(name: String, qty: Double, value: Double) -> String {
        "هيتشال من أول المدة: " + name + " — " + NumberText.plain(qty) + " بقيمة "
            + NumberText.plain(value) + " جنيه. متأكد؟"
    }

    static func removeDebtConfirmation(who: String, amount: Double) -> String {
        "هيتشال الدين الافتتاحي: " + who + " — " + NumberText.plain(amount) + " جنيه. متأكد؟"
    }
}
