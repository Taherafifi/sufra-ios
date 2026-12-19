import Foundation

/// مصروف: cash leaving the drawer to somebody, with nothing coming back in stock.
///
/// It appends to the same `sp` rows the web app's «مصروف نقدي» writes, with the same keys, so
/// the drawer, the supplier debts and the ledger read it the same way on both clients. A
/// payment to a supplier is this row too: the debt it reduces is worked out from `who`.
enum SpendEngine {

    /// The row itself. `id` and `at` are what the web writes and what the ledger sorts by.
    static func row(who: String, amount: Double, date: String, period: Double,
                    id: String, at: Double) -> [String: Any] {
        ["id": id,
         "who": who,
         "a": ((amount) * 100).rounded() / 100,
         "d": date,
         "p": period,
         "at": at]
    }
}

extension SpendEngine {

    /// The suppliers he can record a payment against: the names the books already carry, with
    /// money still owed on them — the web app's own list on its suppliers screen. A name with
    /// nothing owed is not offered, because paying it would be a payment against no debt. An
    /// archived supplier is not offered either: he is still owed what he is owed, and his history
    /// still reads, but he is not somebody the mess deals with any more.
    static func supplierNames(_ doc: BattalionData, archived: [String] = []) -> [String] {
        let hidden = Set(archived)
        return BalanceEngine.debts(doc)
            .filter { $0.value > 0.005 }
            .keys
            .filter { !hidden.contains($0) }
            .sorted()
    }

    /// The picker's last choice: anyone the books do not know. A spend against a name that is not
    /// a supplier is an ordinary drawer expense — it reduces no debt, which is how the web app
    /// records a payment to a plumber or a worker.
    static let otherTag = "__other__"
    static let otherLabel = "حد تاني (مش مورد)"

    /// Why a payment cannot be recorded against this name, or nil when it can.
    static func payProblem(supplier: String, amount: Double) -> String? {
        if supplier.trimmingCharacters(in: .whitespaces).isEmpty { return "اكتب اسم اللي اتدفع له" }
        if !(amount > 0.005) { return "اكتب المبلغ" }
        return nil
    }

    /// Why a spend cannot be deleted here, or nil when it can. A row from a closed period belongs
    /// to that month's record, and the web app refuses it the same way. A settle's own line is not a
    /// spend: it is the other half of a settle record, and deleting it here would leave the record
    /// paid with no money behind it.
    static func deleteProblem(_ spend: Spend, currentPeriod: Double) -> String? {
        if spend.k == "settle" {
            return "السطر ده سطر تصفية، مش مصروف. بيتشال من شاشة التصفية مع التصفية نفسها."
        }
        // a row with no period is not a closed month's row: it is a row the app cannot place, and
        // calling it «من فترة مقفولة» told him something about it that nobody knows
        if spend.per <= 0.005 {
            return "السطر ده مالوش فترة مسجّلة — عيب في السطر نفسه، ومينفعش يتمسح من هنا."
        }
        return spend.per == currentPeriod ? nil : "السطر ده من فترة مقفولة، ومينفعش يتمسح من هنا."
    }

    /// The document after the delete, and whether anything was actually taken out.
    ///
    /// `removed` answers the question the screen used to assume: the alert cleared the row it was
    /// asked about before the button ran, so the delete found nothing, wrote nothing, and the screen
    /// still said «تم». A delete that took nothing out has to be able to say so.
    static func removal(_ raw: [String: Any], id: String, label: String,
                        at millis: Double) -> (doc: [String: Any], removed: Bool) {
        guard let after = removed(raw, id: id, label: label, at: millis) else { return (raw, false) }
        let before = (raw["sp"] as? [[String: Any]])?.count ?? 0
        let now = (after["sp"] as? [[String: Any]])?.count ?? 0
        return (after, now < before)
    }

    /// Why a row cannot be deleted from here, or nil when it can. A row the document kept without an
    /// id cannot be named, and a delete that cannot name its row is a delete of somebody else's.
    static func removeProblem(_ row: Spend) -> String? {
        row.id.isEmpty
            ? "السطر ده مكتوب من غير رقم، فمينفعش يتمسح بالرقم: ممكن يتمسح سطر تاني مكانه. "
                + "لو لازم يتمسح، اعمله من الدفتر."
            : nil
    }

    /// The log line a delete writes, or nil when nothing was deleted: «حذف» over a row that is still
    /// there is a claim the books then have to live with.
    static func deletionLog(removed: Bool, label: String) -> String? {
        removed ? "حذف " + label : nil
    }

    /// The document with one spend taken out and kept in the trash, so it can be brought back —
    /// the web app's delSp.
    /// Nil when either list holds an entry nobody can read: a spend taken out of a list that
    /// cannot be read whole would take the unreadable row with it (item 77ب).
    static func removed(_ raw: [String: Any], id: String, label: String,
                        at millis: Double) -> [String: Any]? {
        var out = raw
        guard !id.isEmpty else { return out }
        guard var rows = DocRows.writable(out["sp"]),
              var trash = DocRows.writable(out["trash"]) else { return nil }
        guard let index = rows.firstIndex(where: { (($0["id"] as? String) ?? "") == id })
        else { return out }
        let row = rows.remove(at: index)
        out["sp"] = rows
        trash.append(["id": id, "kind": "spend", "label": label, "row": row, "at": millis])
        out["trash"] = trash
        return out
    }
}
