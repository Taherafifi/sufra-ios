import Foundation

extension AppModel {

    /// Recording صرف: goods out of the store, no money moving.
    func saveIssue(date: String, item: String, unit: String, qty: Double,
                   count: Double?, note: String, kind: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        let name = item.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else {
            error = "اكتب الصنف"
            return false
        }
        guard qty > 0 else {
            error = "اكتب الكمية اللي اتصرفت"
            return false
        }
        // صرف of a name the store does not hold is the same fault as a meal's ingredient: the stock
        // goes negative for a thing that was never bought, and nothing names it
        if let problem = ItemNames.missing(doc, names: [(name: name, source: kind == "m" ? "i" : "b")]) {
            error = problem
            return false
        }
        // الصرف من المخزن كتابة فيها يوم: اليوم اللي جاي من المنتقي بيتقفل لو قبل بداية الفترة،
        // بنفس جملة المصروف وقبل أي كتابة — ده آخر مسار مؤرخ كان مكشوف
        let day = date.isEmpty ? BooksTime.today() : date
        if let problem = SpendDates.problem(date: day, periodStart: doc.perStart) {
            error = problem
            return false
        }
        var row: [String: Any] = [
            "id": "i" + String(UUID().uuidString.prefix(8)),
            "k": kind,
            "item": name,
            "unit": unit,
            "qty": (qty * 1000).rounded() / 1000,
            "d": day,
            "p": doc.per
        ]
        if let count { row["cnt"] = count }
        if !note.trimmingCharacters(in: .whitespaces).isEmpty { row["note"] = note }

        // a transfer, not a note: the kitchen gains what the store loses. Without this the same
        // goods sat in the store and in the kitchen at once.
        let movement = IssueEngine.stockOut(doc, item: name, unit: unit, qty: qty, kind: kind)
        if let problem = movement.problem {
            error = problem
            return false
        }

        var docJSON = rawDoc
        guard var issues = DocRows.writable(docJSON["iss"]) else { refuseRowsWrite(); return false }
        issues.append(row)
        docJSON["iss"] = issues
        if let out = movement.used {
            var used = docJSON["used"] as? [String: Double] ?? [:]
            used[out.name, default: 0] += out.qty
            docJSON["used"] = used
        }
        appendLog(&docJSON, "صرف \(Theme.number(qty)) \(unit) \(name)" + (kind == "m" ? " (نثريات)" : ""))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    func updateIssue(id: String, date: String, item: String, unit: String, qty: Double,
                     count: Double?, note: String, kind: String) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        var docJSON = rawDoc
        // the same rule as recording one: a name the store does not hold is refused here, not written
        if let problem = ItemNames.missing(doc, names: [(name: item, source: kind == "m" ? "i" : "b")]) {
            error = problem
            return
        }
        guard var issues = DocRows.writable(docJSON["iss"]) else { refuseRowsWrite(); return }
        guard let index = issues.firstIndex(where: { ($0["id"] as? String) == id }) else { return }
        // the store has to move with the figure it is carrying: `used` was written once when the issue
        // was recorded, and rewriting only the row left the shelf short by the old quantity forever
        guard let old = doc.issues.first(where: { $0.id == id }) else { return }
        let edited = IssueEngine.editedUsed(doc, old: old, item: item, unit: unit, qty: qty, kind: kind)
        if let problem = edited.problem {
            error = problem
            return
        }
        issues[index]["k"] = kind
        issues[index]["item"] = item
        issues[index]["unit"] = unit
        issues[index]["qty"] = (qty * 1000).rounded() / 1000
        // تعديل الصرف بيتخطى بوابة الإنشاء لو كتب اليوم على طول: نفس الحكم هنا قبل أي كتابة
        let day = date.isEmpty ? BooksTime.today() : date
        if let problem = SpendDates.problem(date: day, periodStart: doc.perStart) {
            error = problem
            return
        }
        issues[index]["d"] = day
        if let count { issues[index]["cnt"] = count } else { issues[index].removeValue(forKey: "cnt") }
        if note.isEmpty { issues[index].removeValue(forKey: "note") } else { issues[index]["note"] = note }
        docJSON["iss"] = issues
        if let used = edited.used { docJSON["used"] = used }
        appendLog(&docJSON, "تعديل صرف \(item) — \(Theme.number(qty)) \(unit)")
        await push(docJSON, expectedVersion: version)
    }

    func deleteIssue(id: String) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        guard var issues = DocRows.writable(rawDoc["iss"]) else { refuseRowsWrite(); return }
        guard let index = issues.firstIndex(where: { ($0["id"] as? String) == id }) else { return }
        let item = (issues[index]["item"] as? String) ?? ""
        let label = "حذف صرف \(item)"
        // بند ٧٣ب: الحذف من المراقبة كان نهائي بصمت — ولا سطر في السلة ولا طريق للرجوع.
        // دلوقتي بيدخل السلة بنفس السطر زي أي نوع تاني، والتراجع بيتسجّل معاه (بند ٢٥٨).
        guard var docJSON = UndoStack.push(rawDoc, label: label,
                                           at: Date().timeIntervalSince1970 * 1000) else {
            refuseRowsWrite()
            return
        }
        guard var trash = DocRows.writable(docJSON["trash"]) else { refuseRowsWrite(); return }
        trash.append([
            "id": UUID().uuidString,
            "kind": "issue",
            "label": item.isEmpty ? label : item,
            "at": Date().timeIntervalSince1970 * 1000,
            "row": issues[index],
        ])
        docJSON["trash"] = trash
        issues.remove(at: index)
        docJSON["iss"] = issues
        appendLog(&docJSON, label)
        await push(docJSON, expectedVersion: version)
    }
}
