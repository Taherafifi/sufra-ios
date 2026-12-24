import Foundation

/// تعديل وجبة: what an edit does to the books, decided before anything is written.
///
/// A meal's cost and its eaters feed other officers' balances, and once its gas was distributed the
/// meal also holds a share of the cylinder for every man who ate it. So an edit is refused when it
/// would leave a share pointing at nobody or quietly move somebody's balance: the manager is told
/// what is wrong and what to do first, and the document is not touched.
enum MealEdit {

    /// بند ١: الحذف بيشيل **صف واحد**. الصف اللي مالوش معرّف بيتحدد بشكله (الاسم والتاريخ
    /// والوقت والإجمالي)، مش بمعرّف فاضي — `removeAll` بمعرّف فاضي كان بيمسح كل الصفوف اللي من
    /// غير معرّف مع بعض. بيرجّع الصف الخام اللي اتشال (للسلة)، أو nil لو مفيش صف مطابق.
    static func takeOutRow(_ rows: inout [[String: Any]], meal: Meal) -> [String: Any]? {
        let index: Int?
        if meal.id.isEmpty {
            index = rows.firstIndex { row in
                let id = (row["id"] as? String) ?? ""
                guard id.isEmpty else { return false }
                return (row["name"] as? String) == meal.name
                    && (row["date"] as? String) == meal.date
                    && (row["t"] as? String) == meal.t
                    && abs(((row["total"] as? Double) ?? 0) - meal.total) < 0.005
            }
        } else {
            index = rows.firstIndex { ($0["id"] as? String) == meal.id }
        }
        guard let found = index else { return nil }
        return rows.remove(at: found)
    }

    /// Why this edit cannot be made, or nil when it can.
    /// - Parameters:
    ///   - existing: the meal as the document holds it.
    ///   - gasCents: the gas the edit would leave on the meal, in piastres.
    ///   - eaters: the officers the edit would leave on the meal.
    /// السطور اللي في المستند بتجمع كام — نفس دالة السعر اللي الكاتب بيستخدمها
    /// (`MealEngine.lineCost`)، فالمقارنة مش بحساب تاني.
    private static func rd(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    static func storedLinesTotal(_ meal: Meal) -> Double {
        meal.ings.reduce(0.0) { sum, ing in
            sum + MealEngine.lineCost(source: ing.s, qty: ing.use ?? ing.q ?? 0, price: ing.p)
        }
    }

    /// الصف المخزّن مش متفق مع نفسه: سطوره بتجمع مبلغ، وإجماليه المسجّل مبلغ تاني.
    ///
    /// `updateMeal` بيكتب `total` من الـdraft، فأي صف كده بيتغيّر إجماليه **بمجرد فتحه وحفظه** من
    /// غير ما حد يلمس رقم. الرفض بيسمّي الفرق بالقرش، والطريق الوحيد إن الـdraft يخلي الإجمالي زي
    /// المخزّن — يعني اللي بيصلّح بيمسك المبلغ المسجّل، مش بيغيّره بالغلط.
    ///
    /// التسامح **نص قرش (0.005)**: الفلوس في التطبيق بتتقرّب للقرش في كل حد
    /// (`MealEngine.lineCost` · `BalanceEngine.rd`)، فأي فرق أصغر من كده تقريب، وأي فرق من نص
    /// قرش وطالع فلوس حقيقية.
    static func totalMismatch(_ meal: Meal, draft: MealDraft) -> String? {
        let stored = rd(storedLinesTotal(meal))
        let recorded = rd(meal.total)
        guard abs(stored - recorded) > 0.005 else { return nil }
        guard abs(rd(draft.total) - recorded) > 0.005 else { return nil }
        let gap = rd(abs(stored - recorded))
        return "الوجبة دي سطورها بتجمع " + NumberText.plain(stored) + " جنيه، وإجماليها المسجّل "
            + NumberText.plain(recorded) + " جنيه — الفرق " + NumberText.plain(gap)
            + " جنيه. لو حفظت كده، الإجمالي هيتغيّر لوحده. صلّح السطور أو الإجمالي الأول."
    }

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

    /// Why this meal cannot be edited now, or nil when it can. A meal belongs to the period it was
    /// booked in, and an edit writes the open period onto the row: an old meal would be re-booked
    /// into this month and its money would follow it there. A meal with no period on it has nothing
    /// to re-book, so it is not refused.
    static func periodProblem(existing: Meal, currentPeriod: Double) -> String? {
        guard existing.per > 0, currentPeriod > 0 else { return nil }
        if abs(existing.per - currentPeriod) < 0.0001 { return nil }
        return "الوجبة دي مسجلة في فترة قديمة (" + NumberText.plain(existing.per)
            + ")، وتعديلها من هنا هيرحّلها للفترة الحالية (" + NumberText.plain(currentPeriod)
            + "). رجّع الفترة الأول لو لازم تتعدل."
    }

    /// Whether any cylinder other than this one is still in use.
    static func anotherActive(_ cylinders: [[String: Any]], besides id: String) -> Bool {
        cylinders.contains { c in
            let cid = (c["id"] as? String) ?? ""
            return cid != id && (c["closed"] as? Bool) != true && (c["waiting"] as? Bool) != true
        }
    }

    /// Whether the meal carries gas that can be given back to its cylinder.
    static func hasGas(_ meal: Meal) -> Bool {
        (meal.gasCents ?? 0) > 0 || !meal.gasCylinder.isEmpty
    }

    /// The document with the meal's gas given back: the cylinder is made whole again, the meal
    /// holds none, and the edit that was refused becomes possible. This is the way out of a wrong
    /// charge — without it the gas on a meal could never be taken off at all.
    static func gasReversed(_ raw: [String: Any], mealID: String) -> [String: Any]? {
        var out = raw
        guard var meals = DocRows.writable(out["meals"]) else { return nil }
        guard let i = meals.firstIndex(where: { (($0["id"] as? String) ?? "") == mealID })
        else { return nil }
        // what the meal took: the stored figure, or the sum of the shares when the row was written
        // without one. Taking the larger of the two would give the cylinder the same money twice.
        let stored = (meals[i]["gasCents"] as? NSNumber)?.doubleValue ?? 0
        var shared = 0.0
        for share in DocRows.read(meals[i], "gasShares").rows {
            shared += (share["cents"] as? NSNumber)?.doubleValue ?? 0
        }
        let cents = stored > 0.5 ? stored : shared
        let cylinderID = (meals[i]["gasCylinder"] as? String) ?? ""
        meals[i].removeValue(forKey: "gasCents")
        meals[i].removeValue(forKey: "gasCylinder")
        meals[i].removeValue(forKey: "gas")
        // the shares are the officer's own line: leaving them behind kept his 50 on his account
        // after the gas had gone back to the cylinder, and his card read a charge that no longer
        // existed anywhere else
        meals[i].removeValue(forKey: "gasShares")
        out["meals"] = meals
        guard cents > 0, !cylinderID.isEmpty else { return out }

        guard var cylinders = DocRows.writable(out["gasCylinders"]) else { return nil }
        guard let c = cylinders.firstIndex(where: { (($0["id"] as? String) ?? "") == cylinderID })
        else { return out }
        let held = (cylinders[c]["remainingCents"] as? NSNumber)?.doubleValue ?? 0
        let cost = (cylinders[c]["costCents"] as? NSNumber)?.doubleValue ?? 0
        let back = min(cost > 0 ? cost : held + cents, held + cents)
        cylinders[c]["remainingCents"] = back
        if cost > 0 { cylinders[c]["percent"] = ((back / cost) * 100).rounded() }
        if back > 0.5 && !anotherActive(cylinders, besides: cylinderID) {
            cylinders[c].removeValue(forKey: "closed")
        }
        out["gasCylinders"] = cylinders
        return out
    }

    /// The document with a meal's gas share given back to its own cylinder, which opens again so
    /// the value counts as an asset in the open period. The month the charge came from keeps its
    /// record: nothing here touches its months entry, its settlement or its figures.
    /// Nil when the cylinder list holds an entry nobody can read: the list is written whole, and the
    /// write would drop that entry (item 77ب).
    static func gasGivenBack(_ raw: [String: Any], cylinderID: String, cents: Double) -> [String: Any]? {
        guard cents > 0.5, !cylinderID.isEmpty else { return raw }
        var out = raw
        guard var cylinders = DocRows.writable(out["gasCylinders"]) else { return nil }
        guard let i = cylinders.firstIndex(where: { (($0["id"] as? String) ?? "") == cylinderID })
        else { return out }
        let held = (cylinders[i]["remainingCents"] as? NSNumber)?.doubleValue ?? 0
        let cost = (cylinders[i]["costCents"] as? NSNumber)?.doubleValue ?? 0
        let back = min(cost > 0 ? cost : held + cents, held + cents)
        cylinders[i]["remainingCents"] = back
        if cost > 0 { cylinders[i]["percent"] = ((back / cost) * 100).rounded() }
        // it opens again so its value is an asset again; if another cylinder is in use it waits its
        // turn, the same way reopening a stranded one does
        cylinders[i]["closed"] = false
        cylinders[i]["waiting"] = anotherActive(cylinders, besides: cylinderID)
        out["gasCylinders"] = cylinders
        return out
    }

    /// The month a correction came from, as the document labels it: the month the meal was booked
    /// in, or the one the cylinder was settled in, or the open one.
    static func monthName(_ raw: [String: Any], per: Double) -> String {
        let months = DocRows.read(raw, "months").rows
        if let hit = months.last(where: { (($0["per"] as? NSNumber)?.doubleValue ?? 0) == per }),
           let label = hit["label"] as? String, !label.isEmpty {
            return label
        }
        return per > 0 ? "شهر " + String(Int(per)) : "الشهر المفتوح"
    }

    /// How much more the cylinder gives up for this edit: positive when the meal now takes more,
    /// negative when it gives some back.
    static func gasDelta(existing: Meal, gasCents: Int) -> Int {
        gasCents - Int(existing.gasCents ?? 0)
    }

    /// The document with the meal's row replaced and the cylinder moved by the difference. The gas
    /// a meal holds is drawn from one cylinder, so an edit that changes it has to move that same
    /// cylinder by exactly the difference and nothing else.
    /// Nil when the meal list or the cylinder list holds an entry nobody can read: both are written
    /// whole here, and the write would drop what it could not read (item 77ب).
    static func applied(_ raw: [String: Any], row: [String: Any], cylinderID: String,
                        gasDelta: Int) -> [String: Any]? {
        var out = raw
        guard var meals = DocRows.writable(out["meals"]) else { return nil }
        let id = (row["id"] as? String) ?? ""
        if let i = meals.firstIndex(where: { (($0["id"] as? String) ?? "") == id }) {
            meals[i] = row
        } else {
            meals.append(row)
        }
        out["meals"] = meals

        guard gasDelta != 0, !cylinderID.isEmpty else { return out }
        guard var cylinders = DocRows.writable(out["gasCylinders"]) else { return nil }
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
        } else if !anotherActive(cylinders, besides: cylinderID) {
            // only the cylinder that is actually in use reopens: giving gas back to a finished
            // cylinder while another one is live would leave two of them drawing at once
            cylinders[i].removeValue(forKey: "closed")
        }
        out["gasCylinders"] = cylinders
        return out
    }
}
