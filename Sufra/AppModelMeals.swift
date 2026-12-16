import Foundation

extension AppModel {

    /// Port of the web app's addMeal(): same fields written into meals[].
    func saveMeal(_ draft: MealDraft) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil

        let name = draft.name.trimmingCharacters(in: .whitespaces)
        let total = draft.total
        let eaters = Array(draft.eaters)
        let guests = draft.guestN

        if draft.lines.isEmpty && total <= 0 {
            error = "اكتب مكونات الوجبة أو تكلفتها"
            return false
        }
        if eaters.isEmpty && guests == 0 {
            error = "اختار مين أكل، أو حدد عدد الضيوف"
            return false
        }
        if guests > 0 && draft.guestMode == "o" && draft.host.isEmpty {
            error = "اختار الضابط المضيف"
            return false
        }

        let ings: [[String: Any]] = draft.lines
            .filter { !$0.n.trimmingCharacters(in: .whitespaces).isEmpty && draft.num($0.q) > 0 }
            .map { line in
                let q = draft.num(line.q)
                var row: [String: Any] = [
                    "n": line.n.trimmingCharacters(in: .whitespaces),
                    "s": line.s,
                    "q": q,
                    "p": draft.num(line.p),
                    "use": q
                ]
                if line.pieces { row["b"] = "c" }
                return row
            }

        var guest: Any = NSNull()
        if guests > 0 {
            guest = [
                "n": guests,
                "mode": draft.guestMode,
                "host": draft.guestMode == "o" ? draft.host : "",
                "who": draft.guestWho.trimmingCharacters(in: .whitespaces)
            ]
        }

        let row: [String: Any] = [
            "id": "m" + String(UUID().uuidString.prefix(8)),
            "date": draft.date.isEmpty ? today : draft.date,
            "t": draft.type,
            "name": name.isEmpty ? "وجبة" : name,
            "total": (total * 100).rounded() / 100,
            "ings": ings,
            "sub": draft.sub,
            "eaters": eaters,
            "en": eaters.map { id in doc.officers.first { $0.id == id }?.name ?? "" },
            "g": guest,
            "at": Date().timeIntervalSince1970 * 1000,
            "gasShares": [],
            "p": doc.per
        ]

        var docJSON = rawDoc
        var meals = docJSON["meals"] as? [[String: Any]] ?? []
        meals.append(row)
        docJSON["meals"] = meals

        var logLine = "تسجيل وجبة " + (name.isEmpty ? "وجبة" : name) + " "
            + (draft.date.isEmpty ? today : draft.date)
            + " (\(Theme.number(total)) جنيه، \(eaters.count) ضابط"
        if guests > 0 { logLine += " + \(Int(guests)) ضيف" }
        logLine += ")"
        appendLog(&docJSON, logLine)

        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Removes a meal. One whose gas was already distributed is held back, the
    /// same way the web app blocks it.
    func deleteMeal(_ meal: Meal) async {
        if meal.gasCents != nil || !meal.gasCylinder.isEmpty {
            error = "غاز الوجبة اتوزّع. راجع التوزيع قبل حذفها."
            return
        }
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        var docJSON = rawDoc
        var meals = docJSON["meals"] as? [[String: Any]] ?? []
        meals.removeAll { ($0["id"] as? String) == meal.id }
        docJSON["meals"] = meals
        appendLog(&docJSON, "حذف وجبة " + meal.name + " " + meal.date)
        await push(docJSON, expectedVersion: version)
    }
}
