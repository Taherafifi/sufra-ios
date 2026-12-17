import Foundation

/// تعديل وجبة: what an edit does to the books, decided before anything is written.
///
/// A meal's cost and its eaters feed other officers' balances, and once its gas was distributed the
/// meal also holds a share of the cylinder for every man who ate it. So an edit is refused when it
/// would leave a share pointing at nobody or quietly move somebody's balance: the manager is told
/// what is wrong and what to do first, and the document is not touched.
enum MealEdit {

    /// Why this edit cannot be made, or nil when it can.
    /// - Parameters:
    ///   - existing: the meal as the document holds it.
    ///   - gasCents: the gas the edit would leave on the meal, in piastres.
    ///   - eaters: the officers the edit would leave on the meal.
    static func problem(existing: Meal, gasCents: Int, eaters: [String]) -> String? {
        let distributed = (existing.gasCents ?? 0) > 0 || !existing.gasCylinder.isEmpty
        if distributed {
            if Set(eaters) != Set(existing.eaters) {
                return "غاز الوجبة دي اتوزّع على اللي أكلوا، فتغيير الآكلين بيسيب نصيب غاز على حد مش في الوجبة. رجّع توزيع الغاز الأول وبعدها عدّل الآكلين."
            }
            if gasCents <= 0 {
                return "غاز الوجبة دي اتوزّع على الضباط. مش هينفع تشيله من غير ما ترجّع التوزيع الأول."
            }
        } else if gasCents > 0 && eaters.isEmpty {
            return "غاز الوجبة بيتقسم على اللي أكلوا — اختار مين أكل"
        }
        return nil
    }

    /// How much more the cylinder gives up for this edit: positive when the meal now takes more,
    /// negative when it gives some back.
    static func gasDelta(existing: Meal, gasCents: Int) -> Int {
        gasCents - Int(existing.gasCents ?? 0)
    }

    /// The document with the meal's row replaced and the cylinder moved by the difference. The gas
    /// a meal holds is drawn from one cylinder, so an edit that changes it has to move that same
    /// cylinder by exactly the difference and nothing else.
    static func applied(_ raw: [String: Any], row: [String: Any], cylinderID: String,
                        gasDelta: Int) -> [String: Any] {
        var out = raw
        var meals = out["meals"] as? [[String: Any]] ?? []
        let id = (row["id"] as? String) ?? ""
        if let i = meals.firstIndex(where: { (($0["id"] as? String) ?? "") == id }) {
            meals[i] = row
        } else {
            meals.append(row)
        }
        out["meals"] = meals

        guard gasDelta != 0, !cylinderID.isEmpty else { return out }
        var cylinders = out["gasCylinders"] as? [[String: Any]] ?? []
        guard let i = cylinders.firstIndex(where: { (($0["id"] as? String) ?? "") == cylinderID })
        else { return out }
        let held = (cylinders[i]["remainingCents"] as? NSNumber)?.doubleValue ?? 0
        let left = max(0, held - Double(gasDelta))
        cylinders[i]["remainingCents"] = left
        if let cost = (cylinders[i]["costCents"] as? NSNumber)?.doubleValue, cost > 0 {
            cylinders[i]["percent"] = ((left / cost) * 100).rounded()
        }
        if left <= 0.5 {
            cylinders[i]["closed"] = true
        } else {
            cylinders[i].removeValue(forKey: "closed")
        }
        out["gasCylinders"] = cylinders
        return out
    }
}
