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

        // The gas this meal burned comes out of the open cylinder and lands on the men who ate
        // it. Nothing is written if there is no cylinder to take it from, or not enough in it.
        let gasCents = Int(draft.gasCents)
        var gasCylinderID = ""
        if gasCents > 0 {
            guard let cylinder = GasSource.active(doc) else {
                error = "مفيش أنبوبة غاز مفتوحة. سجّل الأنبوبة من المشتريات الأول."
                return false
            }
            guard Double(gasCents) <= cylinder.remainingCents + 0.5 else {
                error = "الباقي في الأنبوبة " + Theme.number(cylinder.remainingCents / 100)
                    + " جنيه بس، مش " + Theme.number(Double(gasCents) / 100)
                return false
            }
            guard !eaters.isEmpty else {
                error = "غاز الوجبة بيتقسم على اللي أكلوا — اختار مين أكل"
                return false
            }
            gasCylinderID = cylinder.id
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

        let gasShares: [[String: Any]] = gasCents > 0
            ? GasEngine.shares(cents: gasCents, eaters: eaters).map { ["id": $0.id, "cents": $0.cents] }
            : []
        var row: [String: Any] = [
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
            "gasShares": gasShares,
            "gasCylinder": gasCylinderID,
            "p": doc.per
        ]
        if gasCents > 0 { row["gasCents"] = gasCents }

        var docJSON = rawDoc
        var meals = docJSON["meals"] as? [[String: Any]] ?? []
        meals.append(row)
        docJSON["meals"] = meals

        if gasCents > 0 {
            var cylinders = docJSON["gasCylinders"] as? [[String: Any]] ?? []
            if let i = cylinders.firstIndex(where: { ($0["id"] as? String) == gasCylinderID }) {
                let held = (cylinders[i]["remainingCents"] as? NSNumber)?.doubleValue ?? 0
                let left = max(0, held - Double(gasCents))
                cylinders[i]["remainingCents"] = left
                if let cost = (cylinders[i]["costCents"] as? NSNumber)?.doubleValue, cost > 0 {
                    cylinders[i]["percent"] = ((left / cost) * 100).rounded()
                }
                if left <= 0.5 { cylinders[i]["closed"] = true }
                docJSON["gasCylinders"] = cylinders
            }
        }

        var logLine = "تسجيل وجبة " + (name.isEmpty ? "وجبة" : name) + " "
            + (draft.date.isEmpty ? today : draft.date)
            + " (\(Theme.number(total)) جنيه، \(eaters.count) ضابط"
        if guests > 0 { logLine += " + \(Int(guests)) ضيف" }
        if gasCents > 0 { logLine += "، غاز " + Theme.number(Double(gasCents) / 100) + " جنيه" }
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
