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
        let name = doc.officers.first { $0.id == officerID }?.name ?? officerID
        let row = SettleEngine.paymentRow(officerID: officerID, name: name, amount: amount,
                                          date: date.isEmpty ? today : date,
                                          receivedBy: receivedBy)

        var docJSON = rawDoc
        var pays = docJSON["pays"] as? [[String: Any]] ?? []
        pays.append(row)
        docJSON["pays"] = pays
        appendLog(&docJSON, "دفعة من \(name) \(Theme.number(amount)) جنيه"
                  + (receivedBy.isEmpty || receivedBy == "الخزنة" ? "" : " — استلمها \(receivedBy)"))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Settling him on the sheet's own number. The fee he paid is a credit against what he
    /// consumed, so what changes hands is his balance minus that fee — `balance − feePaid` — and the
    /// row written is that figure, not a recomputed one. When the fee is more than he consumed there
    /// is no payment to record: the mess pays him, and that money leaves from «مصروف».
    func settleOfficer(_ line: SettleLine, date: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        let net = line.net
        guard abs(net) > 0.005 else {
            error = "حسابه خالص، مفيش حركة تتسجل."
            return false
        }
        let day = date.isEmpty ? today : date
        let incoming = net > 0.005
        let why = SettleEngine.reason(name: line.name,
                                      direction: incoming ? .incoming : .outgoing)
        var docJSON = rawDoc
        if incoming {
            var pays = docJSON["pays"] as? [[String: Any]] ?? []
            pays.append(SettleEngine.paymentRow(officerID: line.officerID, name: line.name,
                                                amount: net, date: day, receivedBy: "الخزنة",
                                                why: why))
            docJSON["pays"] = pays
        } else {
            var spends = docJSON["sp"] as? [[String: Any]] ?? []
            spends.append(SettleEngine.settleOutRow(name: line.name, amount: -net, date: day,
                                                    period: doc.per, why: why))
            docJSON["sp"] = spends
        }
        appendLog(&docJSON, why + " " + Theme.number(abs(net)) + " جنيه")
        await push(docJSON, expectedVersion: version)
        return error == nil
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
