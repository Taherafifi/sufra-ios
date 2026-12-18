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
        var row: [String: Any] = [
            "id": "i" + String(UUID().uuidString.prefix(8)),
            "k": kind,
            "item": name,
            "unit": unit,
            "qty": (qty * 1000).rounded() / 1000,
            "d": date.isEmpty ? today : date,
            "p": doc.per
        ]
        if let count { row["cnt"] = count }
        if !note.trimmingCharacters(in: .whitespaces).isEmpty { row["note"] = note }

        var docJSON = rawDoc
        guard var issues = DocRows.writable(docJSON["iss"]) else { refuseRowsWrite(); return false }
        issues.append(row)
        docJSON["iss"] = issues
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
        issues[index]["k"] = kind
        issues[index]["item"] = item
        issues[index]["unit"] = unit
        issues[index]["qty"] = (qty * 1000).rounded() / 1000
        issues[index]["d"] = date
        if let count { issues[index]["cnt"] = count } else { issues[index].removeValue(forKey: "cnt") }
        if note.isEmpty { issues[index].removeValue(forKey: "note") } else { issues[index]["note"] = note }
        docJSON["iss"] = issues
        appendLog(&docJSON, "تعديل صرف \(item) — \(Theme.number(qty)) \(unit)")
        await push(docJSON, expectedVersion: version)
    }

    func deleteIssue(id: String) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        var docJSON = rawDoc
        guard var issues = DocRows.writable(docJSON["iss"]) else { refuseRowsWrite(); return }
        guard let index = issues.firstIndex(where: { ($0["id"] as? String) == id }) else { return }
        let item = (issues[index]["item"] as? String) ?? ""
        issues.remove(at: index)
        docJSON["iss"] = issues
        appendLog(&docJSON, "حذف صرف \(item)")
        await push(docJSON, expectedVersion: version)
    }
}
