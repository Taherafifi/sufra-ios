import Foundation

extension AppModel {

    /// A payment against an officer's account. Every payment names its officer, because
    /// the balance it reduces lives on his row and nowhere else.
    func payOfficer(officerID: String, amount: Double, date: String, receivedBy: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        guard !officerID.isEmpty else {
            error = "اختار الضابط"
            return false
        }
        guard amount > 0.005 else {
            error = "اكتب مبلغ أكبر من صفر"
            return false
        }
        var row: [String: Any] = [
            "o": officerID,
            "a": (amount * 100).rounded() / 100,
            "d": date.isEmpty ? today : date,
            "r": receivedBy
        ]
        if receivedBy.isEmpty { row["r"] = "الخزنة" }

        var docJSON = rawDoc
        var pays = docJSON["pays"] as? [[String: Any]] ?? []
        pays.append(row)
        docJSON["pays"] = pays
        let name = doc.officers.first { $0.id == officerID }?.name ?? officerID
        appendLog(&docJSON, "دفعة من \(name) \(Theme.number(amount)) جنيه"
                  + (receivedBy.isEmpty || receivedBy == "الخزنة" ? "" : " — استلمها \(receivedBy)"))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Settling him completely: the amount is his own balance, so nothing is left open.
    func settleOfficer(_ row: AccountRow, date: String) async -> Bool {
        await payOfficer(officerID: row.officerID, amount: row.balance, date: date, receivedBy: "الخزنة")
    }

    func deletePayment(at index: Int) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        var docJSON = rawDoc
        var pays = docJSON["pays"] as? [[String: Any]] ?? []
        guard index >= 0, index < pays.count else { return }
        let officerID = (pays[index]["o"] as? String) ?? ""
        let amount = (pays[index]["a"] as? Double) ?? 0
        pays.remove(at: index)
        docJSON["pays"] = pays
        let name = doc.officers.first { $0.id == officerID }?.name ?? officerID
        appendLog(&docJSON, "حذف دفعة \(name) \(Theme.number(amount)) جنيه")
        await push(docJSON, expectedVersion: version)
    }
}
