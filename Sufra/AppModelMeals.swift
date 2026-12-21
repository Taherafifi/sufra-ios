import Foundation

extension AppModel {

    /// Port of the web app's addMeal(): same fields written into meals[].
    func saveMeal(_ draft: MealDraft) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        // one of the eaters is closed by a paid settle: his account went to zero when the money
        // moved, so food charged to him now is charged to an account that is no longer open
        for eater in doc.officers.map({ $0.id }) where draft.eaters.contains(eater) {
            if let why = SettleEngine.settledProblem(doc, officerID: eater) {
                error = why
                return false
            }
        }
        // an ingredient the store does not hold is caught here, where the word is still on his screen:
        // at the save it is only «permission denied» or a phantom line, and neither names the item
        if let problem = ItemNames.missingIngredient(doc, draft) {
            error = problem
            return false
        }
        // a box that holds something that is not a figure stops the meal here with its own sentence
        // (item 44): the total and the gas would otherwise be written from a zero nobody typed
        if let problem = draft.figureProblem {
            error = problem
            return false
        }

        let name = draft.name.trimmingCharacters(in: .whitespaces)
        let total = draft.total
        // the same order the row is written in, so the gas shares and the food shares hand their
        // odd piastre to the same man
        let eaters = MealWriter.ordered(Array(draft.eaters), officers: doc.officers)
        let guests = draft.guestN

        if draft.lines.isEmpty && total <= 0 {
            error = "اكتب مكونات الوجبة أو تكلفتها"
            return false
        }
        // the numbers and the day the meal is written with: a zero cost charges nobody, a negative
        // line takes money off a man who ate, and a date the books cannot read drops the meal out
        // of its month. All three used to be written as given.
        if let problem = MealWriter.problem(draft, periodStart: doc.perStart) {
            error = problem
            return false
        }
        // ٢٥٩ب: الصف المخزّن اللي سطوره مش متفقة مع إجماليه بيتغيّر مبلغه بمجرد فتحه وحفظه.
        if let problem = MealEdit.totalMismatch(meal, draft: draft) {
            error = problem
            return false
        }
        // more than the shelf holds is refused whole: nothing is written, and the form keeps what
        // he typed so he can fix the figure instead of starting again
        if let problem = MealWriter.stockProblem(doc, draft: draft) {
            error = problem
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

        let gasShares: [[String: Any]] = gasCents > 0
            ? GasEngine.shares(cents: gasCents, eaters: eaters).map { ["id": $0.id, "cents": $0.cents] }
            : []
        let row = MealWriter.row(draft: draft, officers: doc.officers, per: doc.per,
                                 id: "m" + String(UUID().uuidString.prefix(8)),
                                 at: Date().timeIntervalSince1970 * 1000,
                                 today: today,
                                 gasCents: gasCents,
                                 gasCylinderID: gasCylinderID,
                                 gasShares: gasShares)

        var docJSON = rawDoc
        guard var meals = DocRows.writable(docJSON["meals"]) else { refuseRowsWrite(); return false }
        meals.append(row)
        docJSON["meals"] = meals

        if gasCents > 0 {
            guard var cylinders = DocRows.writable(docJSON["gasCylinders"]) else {
                refuseRowsWrite()
                return false
            }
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

    /// Edits a meal in place: the row keeps its id and every field this build does not model, and
    /// the gas it holds is re-split and the cylinder moved by exactly the difference. A meal whose
    /// gas was already distributed cannot have its eaters changed or its gas removed, because that
    /// would leave a share on a man no longer in the meal; the edit is refused with the reason.
    func updateMeal(_ meal: Meal, draft: MealDraft) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        guard Config.mayWrite(battalionID: battalionID) else {
            error = Config.readOnlyNote
            return false
        }
        error = nil
        // one of the eaters is closed by a paid settle: his account went to zero when the money
        // moved, so food charged to him now is charged to an account that is no longer open
        for eater in doc.officers.map({ $0.id }) where draft.eaters.contains(eater) {
            if let why = SettleEngine.settledProblem(doc, officerID: eater) {
                error = why
                return false
            }
        }
        // an ingredient the store does not hold is caught here, where the word is still on his screen:
        // at the save it is only «permission denied» or a phantom line, and neither names the item
        if let problem = ItemNames.missingIngredient(doc, draft) {
            error = problem
            return false
        }
        // a box that holds something that is not a figure stops the meal here with its own sentence
        // (item 44): the total and the gas would otherwise be written from a zero nobody typed
        if let problem = draft.figureProblem {
            error = problem
            return false
        }

        // the same order the row is written in, so the gas shares and the food shares hand their
        // odd piastre to the same man
        let eaters = MealWriter.ordered(Array(draft.eaters), officers: doc.officers)
        let guests = draft.guestN
        let gasCents = Int(draft.gasCents)

        if draft.lines.isEmpty && draft.total <= 0 {
            error = "اكتب مكونات الوجبة أو تكلفتها"
            return false
        }
        // ٢٥٩: التعديل كان بيعدّي من غير بوابة الفترة، فوجبة تاريخها يتنقل لشهر مقفول وبتتكتب،
        // ومعاه تاريخ مشوّه وتكلفة صفر. دي **نفس** بوابة الإضافة (`MealWriter.problem`، سطر ٤٤)
        // بالحرف — نفس الدالة، مش نسخة تانية منها، ونفس `perStart` بتاع المستند.
        if let problem = MealWriter.problem(draft, periodStart: doc.perStart) {
            error = problem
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
        if let problem = MealEdit.periodProblem(existing: meal, currentPeriod: doc.per) {
            error = problem
            return false
        }
        if let problem = MealEdit.problem(existing: meal, gasCents: gasCents, eaters: eaters) {
            error = problem
            return false
        }
        // the same rule on the edit: raising a meal above the shelf is refused, and the old row is
        // left exactly as it was
        if let problem = MealWriter.stockProblem(doc, draft: draft, replacing: meal) {
            error = problem
            return false
        }

        var gasCylinderID = meal.gasCylinder
        if gasCents > 0 && gasCylinderID.isEmpty {
            guard let cylinder = GasSource.active(doc) else {
                error = "مفيش أنبوبة غاز مفتوحة. سجّل الأنبوبة من المشتريات الأول."
                return false
            }
            gasCylinderID = cylinder.id
        }

        // the cylinder gives up the difference and nothing else, so the books never draw a
        // piastre twice for the same gas
        let delta = MealEdit.gasDelta(existing: meal, gasCents: gasCents)
        if delta > 0 {
            guard let cylinder = doc.gasCylinders.first(where: { $0.id == gasCylinderID }) else {
                error = "مفيش أنبوبة الغاز اللي كانت على الوجبة دي."
                return false
            }
            guard Double(delta) <= cylinder.remainingCents + 0.5 else {
                error = "الباقي في الأنبوبة " + Theme.number(cylinder.remainingCents / 100)
                    + " جنيه بس، مش " + Theme.number(Double(delta) / 100)
                return false
            }
        }

        let gasShares: [[String: Any]] = gasCents > 0
            ? GasEngine.shares(cents: gasCents, eaters: eaters).map { ["id": $0.id, "cents": $0.cents] }
            : []
        let base = DocRows.read(rawDoc, "meals").rows
            .first { (($0["id"] as? String) ?? "") == meal.id } ?? [:]
        let at = (base["at"] as? NSNumber)?.doubleValue ?? Date().timeIntervalSince1970 * 1000
        let row = MealWriter.row(draft: draft, officers: doc.officers, per: doc.per,
                                 id: meal.id,
                                 at: at,
                                 today: today,
                                 gasCents: gasCents,
                                 gasCylinderID: gasCents > 0 ? gasCylinderID : "",
                                 gasShares: gasShares,
                                 base: base)
        let cylinderToMove = meal.gasCylinder.isEmpty ? gasCylinderID : meal.gasCylinder
        guard let next = MealEdit.applied(rawDoc, row: row, cylinderID: cylinderToMove,
                                          gasDelta: delta) else {
            refuseRowsWrite()
            return false
        }
        var docJSON = next
        appendLog(&docJSON, "تعديل وجبة " + meal.name + " " + HomeEngine.dayLabel(meal.date)
                  + " (" + Theme.number(draft.total) + " جنيه)")
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Gives a meal's gas back to its cylinder, so a wrong charge can be undone and the meal can
    /// be edited or deleted afterwards.
    func reverseMealGas(_ meal: Meal) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        guard MealEdit.hasGas(meal) else {
            error = "الوجبة دي مفيهاش غاز يتشال."
            return false
        }
        // a cylinder settled in a month that has closed is not moved from here: its figures are
        // what that month was closed on. The delete is the way through — it gives the share back to
        // the cylinder as an asset in the open period and leaves the closed month alone.
        if let settled = doc.gasCylinders.first(where: { $0.id == meal.gasCylinder })?.settledPeriod,
           settled < doc.per {
            let month = MealEdit.monthName(rawDoc, per: settled)
            error = "غاز الوجبة دي اتقفل على " + month + "، وأرقام الشهر المقفول ما بتتغيّرش من هنا. "
                + "امسح الوجبة بدل ما ترجّع التوزيع: نصيب الغاز بيرجع للأنبوبة كأصل في الشهر المفتوح، "
                + "و" + month + " بيفضل زي ما هو."
            return false
        }
        guard let next = MealEdit.gasReversed(rawDoc, mealID: meal.id) else {
            error = "مش لاقي الوجبة."
            return false
        }
        var docJSON = next
        appendLog(&docJSON, "رجّع توزيع غاز وجبة " + meal.name + " " + HomeEngine.dayLabel(meal.date))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Removes a meal. A meal whose gas was already distributed goes through: the gas it held goes
    /// back to its own cylinder and the cylinder opens again, so the value is an asset in the open
    /// period. The month the charge came from keeps its record untouched, and the log names it.
    func deleteMeal(_ meal: Meal) async {
        guard session != nil, !battalionID.isEmpty else { return }
        error = nil
        let label = "حذف وجبة " + meal.name + " " + HomeEngine.dayLabel(meal.date)
        // الحذف بيتسجّل قبل ما يتعمل: نسخة المستند كلها على ستاك «تراجع» (بند ٢٥٨). النسخة دي
        // هي اللي بترجّع الوجبة **بكل حقولها** — الأكلين والكميات والغاز — لأنها بترجّع المستند
        // نفسه، مش صف واحد. نفس النمط اللي في `AppModelMonitor.applyPlan:18`.
        guard var docJSON = UndoStack.push(rawDoc, label: label,
                                           at: Date().timeIntervalSince1970 * 1000) else {
            refuseRowsWrite()
            return
        }
        let cents = meal.gasCents ?? 0
        var line = label
        if cents > 0.5 && !meal.gasCylinder.isEmpty {
            guard let givenBack = MealEdit.gasGivenBack(docJSON, cylinderID: meal.gasCylinder,
                                                        cents: cents) else {
                refuseRowsWrite()
                return
            }
            docJSON = givenBack
            let from = MealEdit.monthName(rawDoc, per: meal.per > 0 ? meal.per : doc.per)
            line += ": رجّع " + Theme.number(cents / 100) + " جنيه غاز للأنبوبة "
                + String(meal.gasCylinder.suffix(4)) + " كأصل في الشهر المفتوح — التصحيح على " + from
        }
        guard var meals = DocRows.writable(docJSON["meals"]) else { refuseRowsWrite(); return }
        // الصف الخام زي ما هو في المستند، مش معاد بناؤه من `Meal`: ده اللي بيخلي اللي راجع من
        // السلة هو السطر نفسه بالحرف.
        let raw = meals.first { ($0["id"] as? String) == meal.id }
        meals.removeAll { ($0["id"] as? String) == meal.id }
        docJSON["meals"] = meals
        // والحذف بيتسجّل في السلة زي كل حذف تاني، وإلا الوجبة بتختفي من غير أثر (بند ٢٥٨)
        if let raw {
            guard var trash = DocRows.writable(docJSON["trash"]) else { refuseRowsWrite(); return }
            trash.append([
                "id": UUID().uuidString,
                "kind": "meal",
                "label": label,
                "at": Date().timeIntervalSince1970 * 1000,
                "row": raw,
            ])
            docJSON["trash"] = trash
        }
        appendLog(&docJSON, line)
        await push(docJSON, expectedVersion: version)
    }
}
