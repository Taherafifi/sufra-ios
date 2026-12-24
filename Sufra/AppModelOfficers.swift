import Foundation

extension AppModel {

    /// The roster: adding officers in bulk, editing one, removing one to the trash, and
    /// recording leave. Everything writes the battalion document the same way the other
    /// screens do, and every change leaves a line in the log.
    func addOfficers(_ pairs: [(name: String, phone: String)]) async -> Int {
        guard session != nil, !battalionID.isEmpty else { return 0 }
        error = nil
        let clean = pairs.filter { !$0.name.isEmpty }
        guard !clean.isEmpty else {
            error = "اكتب اسم واحد على الأقل"
            return 0
        }
        var docJSON = rawDoc
        guard var officers = DocRows.writable(docJSON["officers"]) else {
            refuseRowsWrite()
            return 0
        }
        var added = 0
        for pair in clean {
            // the same name twice is the same officer, not a second one
            if officers.contains(where: { (($0["name"] as? String) ?? "") == pair.name }) { continue }
            var row: [String: Any] = [
                "id": "o" + String(UUID().uuidString.prefix(8)),
                "name": pair.name,
                "req": doc.fee,
                // he joins the mess the day he is added: his days are counted from here, and the
                // sheet can move it back when he joined earlier. A roll entered on one day all
                // carries the same date, so the shares stay equal, exactly as before.
                "from": today
            ]
            if !pair.phone.isEmpty { row["ph"] = pair.phone }
            officers.append(row)
            added += 1
        }
        guard added > 0 else {
            error = "الأسماء دي متسجلة قبل كده"
            return 0
        }
        docJSON["officers"] = officers
        appendLog(&docJSON, "إضافة \(added) ضابط: " + clean.map { $0.name }.joined(separator: "، "))
        await push(docJSON, expectedVersion: version)
        return error == nil ? added : 0
    }

    func updateOfficer(id: String, name: String, required: Double, paid: Double, phone: String,
                       from: String = "") async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            error = "اسم الضابط مطلوب"
            return
        }
        var docJSON = rawDoc
        guard var officers = DocRows.writable(docJSON["officers"]) else { refuseRowsWrite(); return }
        guard let index = officers.firstIndex(where: { ($0["id"] as? String) == id }) else { return }
        let before = (officers[index]["name"] as? String) ?? ""
        // his settle already took the fee off his account and paid out the rest. Rewriting `dep` and
        // the cash row here would put money in الخزنة that nobody handed over, and would rewrite the
        // deposit row his settle was settled against.
        let closed = SettleEngine.closedByPaidSettle(doc, officerID: id)
        officers[index]["name"] = trimmed
        officers[index]["req"] = (required * 100).rounded() / 100
        if !closed { officers[index]["dep"] = (paid * 100).rounded() / 100 }
        officers[index]["ph"] = phone
        // «داخل الميس من يوم»: written as a date, and taken off the row when he was there from the
        // start — an empty field is a real answer, not a value to keep
        let joinDay = from.trimmingCharacters(in: .whitespaces)
        let wasJoined = (officers[index]["from"] as? String) ?? ""
        if joinDay.isEmpty { officers[index].removeValue(forKey: "from") }
        else { officers[index]["from"] = joinDay }
        docJSON["officers"] = officers

        // a fee paid is money in the drawer, so it is a deposit row and not only a number on his
        // row: one row per officer for the open period, adjusted instead of added, so الخزنة،
        // الحساب، الكشف and التصفية all read the same figure
        if !closed {
            guard var deps = DocRows.writable(docJSON["deps"]) else { refuseRowsWrite(); return }
            deps.removeAll { row in
                guard (row["o"] as? String) == id else { return false }
                return (row["cash"] as? Bool) != false && (row["folded"] as? Bool) != true
            }
            if paid > 0.005 {
                deps.append(["o": id, "a": (paid * 100).rounded() / 100, "cash": true,
                             "folded": false, "d": today])
            }
            docJSON["deps"] = deps
        }
        var line = "تعديل بيانات " + trimmed
        if before != trimmed { line += " (كان " + before + ")" }
        line += " — المطلوب \(Theme.number(required))، المدفوع \(Theme.number(paid))"
        if wasJoined != joinDay {
            line += joinDay.isEmpty ? "، ومن أول الشهر في الميس" : "، وداخل الميس من " + joinDay
        }
        if closed { line += " (المدفوع ما اتغيرش: حسابه مقفول بتصفية مدفوعة)" }
        appendLog(&docJSON, line)
        await push(docJSON, expectedVersion: version)
    }

    /// Deleting keeps the row in the trash for 30 days, the same rule السلة applies to
    /// everything else, so a mistaken delete can be undone.
    func deleteOfficer(id: String) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        guard var officers = DocRows.writable(rawDoc["officers"]) else { refuseRowsWrite(); return }
        guard let index = officers.firstIndex(where: { ($0["id"] as? String) == id }) else { return }
        let name = (officers[index]["name"] as? String) ?? ""
        // every block at once, each with its figure: the meals, an unpaid settle, the fee he paid
        // and whatever his account stands at
        let problems = OfficerEngine.deleteProblems(doc, officerID: id)
        if !problems.isEmpty {
            error = problems.joined(separator: "\n")
            return
        }
        // بند ٢٥٨: الحذف بيسجّل نسخة على ستاك «تراجع» كمان، مش سطر سلة بس — وإلا كارت
        // التراجع ما بيظهرش والحذف ما بيتاخدش назад غير من السلة.
        guard var docJSON = UndoStack.push(rawDoc, label: "حذف ضابط " + name,
                                           at: Date().timeIntervalSince1970 * 1000) else {
            refuseRowsWrite()
            return
        }
        guard var trash = DocRows.writable(docJSON["trash"]) else { refuseRowsWrite(); return }
        trash.append([
            "id": UUID().uuidString,
            "kind": "officer",
            "at": Date().timeIntervalSince1970 * 1000,
            "row": officers[index]
        ])
        docJSON["trash"] = trash
        officers.remove(at: index)
        docJSON["officers"] = officers
        appendLog(&docJSON, "حذف ضابط " + name + " (في السلة 30 يوم)")
        await push(docJSON, expectedVersion: version)
    }

    func addLeave(officerID: String, from: String, to: String, note: String) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        guard !officerID.isEmpty else {
            error = "اختار الضابط"
            return
        }
        guard !from.isEmpty, !to.isEmpty else {
            error = "اكتب من وإلى"
            return
        }
        guard from <= to else {
            error = "تاريخ البداية بعد النهاية"
            return
        }
        var docJSON = rawDoc
        guard var leaves = DocRows.writable(docJSON["leaves"]) else { refuseRowsWrite(); return }
        leaves.append(["o": officerID, "from": from, "to": to, "note": note])
        docJSON["leaves"] = leaves
        let name = doc.officers.first { $0.id == officerID }?.name ?? officerID
        appendLog(&docJSON, "تسجيل إجازة \(name) من \(from) إلى \(to)")
        await push(docJSON, expectedVersion: version)
    }
}
