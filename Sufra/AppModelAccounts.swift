import Foundation

extension AppModel {

    /// A payment against an officer's account. Every payment names its officer, because
    /// the balance it reduces lives on his row and nowhere else.
    func payOfficer(officerID: String, amount: Double, date: String, receivedBy: String,
                    id: String = UUID().uuidString) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        // a man closed by a paid settle: his account went to zero when the money moved, so a payment
        // recorded now collects money for an account that is no longer open
        if let why = SettleEngine.settledProblem(doc, officerID: officerID) {
            error = why
            return false
        }
        guard !officerID.isEmpty else {
            error = "اختار الضابط"
            return false
        }
        guard amount > 0.005 else {
            error = "اكتب مبلغ أكبر من صفر"
            return false
        }
        // اليوم والفترة بيتكتبوا مع بعض: دفعة بتاريخ من شهر قفل بتخرج من شهر ما بقتش مفتوحة.
        // نفس الجملة اللي شاشة المصروف بتستخدمها، من `SpendDates` — مكان واحد للحكم.
        let day = date.isEmpty ? today : date
        if let why = SpendDates.problem(date: day, periodStart: doc.perStart) {
            error = why
            return false
        }
        // a collection is capped at what he actually owes: a larger figure collects money for an
        // account that does not owe it, and the extra then sits on no screen at all
        let standing = BalanceEngine.accounts(doc).rows.first { $0.officerID == officerID }?.standing ?? 0
        if let why = PaymentsEngine.collectProblem(standing: standing, amount: amount) {
            error = why
            return false
        }
        let name = doc.officers.first { $0.id == officerID }?.name ?? officerID
        let row = SettleEngine.paymentRow(officerID: officerID, name: name, amount: amount,
                                          date: day,
                                          receivedBy: receivedBy, id: id)

        var docJSON = rawDoc
        guard var pays = DocRows.writable(docJSON["pays"]) else { refuseRowsWrite(); return false }
        // the same key twice is the same payment: a double tap cannot record it twice
        if pays.contains(where: { ($0["id"] as? String) == id }) { return true }
        pays.append(row)
        docJSON["pays"] = pays
        appendLog(&docJSON, "دفعة من \(name) \(Theme.number(amount)) جنيه"
                  + (receivedBy.isEmpty || receivedBy == "الخزنة" ? "" : " — استلمها \(receivedBy)"))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Records the settle the sheet computed, with its amount and «لسه». Nothing moves yet: the
    /// till is only touched when he answers that the money actually moved.
    func recordSettle(_ line: SettleLine, date: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        guard abs(line.net) > 0.005 else {
            error = "حسابه خالص، مفيش تصفية تتسجل."
            return false
        }
        // تصفية بتاريخ من شهر قفل بتحرك فلوس جوه شهر ما بقتش مفتوحة — نفس حكم المصروف
        // (`SpendDates`)، ومكانه قبل أي كتابة، مش بعدها.
        let day = date.isEmpty ? today : date
        if let problem = SpendDates.problem(date: day, periodStart: doc.perStart) {
            error = problem
            return false
        }
        // one settle to a man: his account is closed by it, so a second one would close nothing
        // and could pay him twice
        if let existing = SettleEngine.settle(doc, officerID: line.officerID) {
            error = existing.paid
                ? "تصفية " + existing.name + " اتدفعت خلاص وحسابه مقفول."
                : "في تصفية مسجّلة لـ" + existing.name + " لسه ما اتدفعتش — اقفلها الأول."
            return false
        }
        // his account cannot close while money is still open against him: a custody the treasury
        // has not got back and a shortage he has not paid are each named with their own figure
        if let why = SettleBlock.problem(doc, officerID: line.officerID) {
            error = why
            return false
        }
        let why = SettleEngine.reason(name: line.name,
                                      direction: line.net > 0.005 ? .incoming : .outgoing)
        let row = SettleEngine.record(line, date: day, why: why)
        guard settleListsWritable() else { return false }
        guard let recorded = SettleEngine.recorded(rawDoc, row: row) else {
            error = SettleEngine.unreadableRowsNote
            return false
        }
        var docJSON = recorded
        appendLog(&docJSON, "تسجيل تصفية " + line.name + " " + Theme.number(abs(line.net))
                  + " جنيه (لسه ما اتدفعتش)")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// تصفية صفر — الطريق الصريح لضابط حسابه خالص.
    ///
    /// `recordSettle` بيرفض الصافي صفر عن قصد: الشاشة بتحسب الصافي، وتصفية صفر تتحسب بالغلط
    /// مالهاش معنى. بس من غير سطر تصفية مفيش خروج (`OfficerEngine.moneyProblems`)، فالضابط اللي
    /// كل أرقامه صفر كان بيتحبس: الرسالة بتقول «مفيش تصفية» ومفيش طريقة يعملها. الطريق ده صريح
    /// ومقصود: بيسجّل السطر وبعدها بيقفله مدفوع، ومفيش فلوس بتتحرك لأن مفيش فلوس.
    func recordZeroSettle(officerID: String, name: String, date: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        guard let officer = doc.officers.first(where: { $0.id == officerID }) else {
            error = "الضابط ده مش في قايمة الضباط."
            return false
        }
        let day = date.isEmpty ? today : date
        if let problem = SpendDates.problem(date: day, periodStart: doc.perStart) {
            error = problem
            return false
        }
        if let existing = SettleEngine.settle(doc, officerID: officerID) {
            error = existing.paid
                ? "تصفية " + existing.name + " اتدفعت خلاص وحسابه مقفول."
                : "في تصفية مسجّلة لـ" + existing.name + " لسه ما اتدفعتش — اقفلها الأول."
            return false
        }
        if let why = SettleBlock.problem(doc, officerID: officerID) {
            error = why
            return false
        }
        let line = SettleLine(officerID: officerID, name: name, balance: 0, feePaid: 0,
                              feeRequired: officer.req ?? 0)
        let why = SettleEngine.reason(name: name, direction: .outgoing)
        let row = SettleEngine.record(line, date: day, why: why)
        guard settleListsWritable() else { return false }
        guard let recorded = SettleEngine.recorded(rawDoc, row: row) else {
            error = SettleEngine.unreadableRowsNote
            return false
        }
        guard let settleID = row["id"] as? String,
              let closed = SettleEngine.markedPaid(recorded, settleID: settleID) else {
            error = SettleEngine.unreadableRowsNote
            return false
        }
        var docJSON = closed
        appendLog(&docJSON, "تصفية " + name + " — حسابه خالص، اتقفل بسطر تصفية صفر")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// The answer that the money moved. The movement is written against the settle's own id, once,
    /// so a second press cannot move money twice even if the screen let it through.
    func confirmSettlePaid(_ settleID: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        let settle = doc.settles.first { $0.id == settleID }
        guard let settle else {
            error = "مفيش تصفية بالرقم ده."
            return false
        }
        if settle.paid { return true }
        if let why = SettleBlock.problem(doc, officerID: settle.officer) {
            error = why
            return false
        }
        guard settleListsWritable() else { return false }
        // he pays what he owes at the actual moment of payment: the net is recomputed from the
        // document now and the movement carries that figure, not the one frozen when it was
        // recorded. After this press the settle is paid and never moves again.
        //
        // Off the roster there is no account to recompute. He decided that settle is paid at the
        // figure it was recorded at, with the reason written on the movement itself, so the money
        // stays explainable and is never quietly unpayable. The ordinary refusal below is unchanged:
        // a man still on the roll whose figures moved while the sheet was open is not paid a stale
        // number.
        let paid: Double
        let note: String?
        if let live = SettleEngine.liveNet(doc, officerID: settle.officer) {
            paid = live
            note = nil
        } else {
            paid = settle.net
            note = SettleEngine.offRosterNote(settle)
        }
        // nothing to move: marking it paid would close the settle with the books exactly where they
        // were, and the screen would say the money moved
        let outcome = SettleEngine.paidResult(rawDoc, settleID: settleID, net: paid, note: note)
        guard let next = outcome.doc else {
            error = outcome.problem ?? "مفيش تصفية بالرقم ده."
            return false
        }
        var docJSON = next
        if abs(paid - settle.net) > 0.005 {
            appendLog(&docJSON, "تصفية " + settle.name + " اتحدّثت على الأرقام الحالية قبل الدفع: كانت "
                      + Theme.number(abs(settle.net)) + " وبقت " + Theme.number(abs(paid)))
        }
        var line = "تصفية " + settle.name + " اتدفعت: "
            + Theme.number(abs(paid)) + " جنيه — خرج من الضباط"
        if let note { line += " (" + note + ")" }
        appendLog(&docJSON, line)
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// The way back from a press by mistake, until the month closes: he returns to the roll exactly as
    /// he was, the settle's movements come out of the ledger and the record goes. After the close
    /// there is no way back, and the screen says so before the press.
    func restoreSettle(_ settleID: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        guard let settle = doc.settles.first(where: { $0.id == settleID }) else {
            error = "مفيش تصفية بالرقم ده."
            return false
        }
        if let why = SettleEngine.restoreProblem(rawDoc, settleID: settleID) {
            error = why
            return false
        }
        guard settleListsWritable() else { return false }
        guard let next = SettleEngine.restored(rawDoc, settleID: settleID) else {
            error = "ما رجعش. جرّب تاني."
            return false
        }
        var docJSON = next
        appendLog(&docJSON, SettleEngine.restoreNote(settle))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// A settle writes five lists at once. When one of them holds an entry nobody can read, the
    /// write is refused by name instead of dropping that entry and the money it stood for
    /// (item 77ب).
    private func settleListsWritable() -> Bool {
        guard SettleEngine.writableLists(rawDoc) != nil else {
            error = SettleEngine.unreadableRowsNote
            return false
        }
        return true
    }

    /// Taking back a settle that was recorded by mistake, while it is still «لسه». Nothing else
    /// changes: no money moved, so there is nothing to move back.
    func cancelSettle(_ settleID: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        guard let settle = doc.settles.first(where: { $0.id == settleID }) else {
            error = "مفيش تصفية بالرقم ده."
            return false
        }
        guard !settle.paid else {
            error = "التصفية دي اتدفعت والفلوس اتحركت، فمينفعش تتلغي. صلّح اللي فيها من «الحساب»."
            return false
        }
        guard settleListsWritable() else { return false }
        guard let next = SettleEngine.cancelled(rawDoc, settleID: settleID) else {
            error = "التصفية ما اتلغتش. جرّب تاني."
            return false
        }
        var docJSON = next
        appendLog(&docJSON, "إلغاء تصفية " + settle.name + " " + Theme.number(abs(settle.net))
                  + " جنيه (لسه، والفلوس ما اتحركتش)")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    func deletePayment(at index: Int) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        var docJSON = rawDoc
        guard let pays = DocRows.writable(docJSON["pays"]) else { refuseRowsWrite(); return }
        guard index >= 0, index < pays.count else { return }
        // A settle writes its movement under its own id. Deleting it from a list would move the money
        // and leave the man closed: the till drops, his account stays at zero, the card opens a gap
        // and التصفية still says «اتدفع». It is undone from التصفية, not from here.
        if let rowID = pays[index]["id"] as? String, rowID.hasPrefix(SettleEngine.movementPrefix) {
            error = "الحركة دي حركة تصفية، مش دفعة. مش بتتحذف من هنا: التصفية اللي اتدفعت ما بترجعش، "
                + "ولو لسه «لسه» الغيها من «التصفية»."
            return
        }
        let officerID = (pays[index]["o"] as? String) ?? ""
        let amount = (pays[index]["a"] as? Double) ?? 0
        let name = doc.officers.first { $0.id == officerID }?.name ?? officerID
        // بند ٢٥٨: الحذف بيسجّل نسخة على ستاك «تراجع» قبل ما يشيل السطر.
        guard let snapshotted = UndoStack.push(docJSON, label: "حذف دفعة \(name) \(Theme.number(amount)) جنيه",
                                               at: Date().timeIntervalSince1970 * 1000) else {
            refuseRowsWrite()
            return
        }
        docJSON = snapshotted
        guard var paysNow = DocRows.writable(docJSON["pays"]) else { refuseRowsWrite(); return }
        guard index >= 0, index < paysNow.count else { return }
        paysNow.remove(at: index)
        docJSON["pays"] = paysNow
        appendLog(&docJSON, "حذف دفعة \(name) \(Theme.number(amount)) جنيه")
        await push(docJSON, expectedVersion: version)
    }
}
