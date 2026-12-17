import Foundation

extension AppModel {

    /// Starts a cylinder that was bought while another was open. Refused while one is still in
    /// use, with the web app's own sentence: it has to be closed on what is left first.
    func activateWaitingCylinder(_ id: String) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        if let problem = GasEngine.activationProblem(doc) {
            error = problem
            return false
        }
        guard GasSource.waiting(doc).contains(where: { $0.id == id }) else {
            error = "الأنبوبة دي مش مستنية دورها."
            return false
        }
        var docJSON = rawDoc
        var cylinders = docJSON["gasCylinders"] as? [[String: Any]] ?? []
        if let i = cylinders.firstIndex(where: { ($0["id"] as? String) == id }) {
            cylinders[i]["waiting"] = false
            docJSON["gasCylinders"] = cylinders
        }
        appendLog(&docJSON, "بدء استخدام الأنبوبة " + String(id.suffix(4)))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Parks the open cylinder on what is left in it and starts the waiting one, the web app's
    /// own swap. Nothing is distributed here: the parked cylinder keeps its remainder and the new
    /// one takes the meals from now on.
    func parkOpenCylinderAndStartWaiting() async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        if let problem = GasEngine.swapProblem(doc) {
            error = problem
            return false
        }
        guard let open = GasSource.active(doc), let next = GasSource.waiting(doc).first else {
            error = GasEngine.swapProblem(doc) ?? "مفيش تبديل ممكن."
            return false
        }
        var docJSON = rawDoc
        var cylinders = docJSON["gasCylinders"] as? [[String: Any]] ?? []
        for i in cylinders.indices {
            let id = (cylinders[i]["id"] as? String) ?? ""
            if id == open.id { cylinders[i]["waiting"] = true }
            if id == next.id { cylinders[i]["waiting"] = false }
        }
        docJSON["gasCylinders"] = cylinders
        appendLog(&docJSON, "الأنبوبة " + String(open.id.suffix(4)) + " اتقفلت على "
                  + Theme.number(open.remainingCents / 100) + " جنيه، وبدأ استخدام " + String(next.id.suffix(4)))
        await push(docJSON, expectedVersion: version)
        return error == nil
    }

    /// Spreads a cylinder's consumed value over the meals marked as using it, and writes each
    /// meal's own shares over the men who ate it. Nothing is written unless the whole plan is
    /// sound: a distribution that overdraws the cylinder is refused rather than clamped.
    func distributeGas(cylinderID: String, leftInCylinder: Double) async -> Bool {
        guard session != nil, !battalionID.isEmpty else { return false }
        error = nil
        let plan = GasEngine.plan(doc, cylinderID: cylinderID, leftInCylinder: leftInCylinder)
        guard plan.ok else {
            error = plan.error
            return false
        }

        var docJSON = rawDoc
        var meals = docJSON["meals"] as? [[String: Any]] ?? []
        for (index, mealID) in plan.meals.enumerated() {
            guard let i = meals.firstIndex(where: { ($0["id"] as? String) == mealID }) else { continue }
            let cents = plan.cents(forMealAt: index)
            let eaters = (meals[i]["eaters"] as? [String]) ?? []
            let shareRows: [[String: Any]] = GasEngine.shares(cents: cents, eaters: eaters)
                .map { ["id": $0.id, "cents": $0.cents] }
            meals[i]["gasCents"] = cents
            meals[i]["gasShares"] = shareRows
        }
        docJSON["meals"] = meals

        var cylinders = docJSON["gasCylinders"] as? [[String: Any]] ?? []
        if let i = cylinders.firstIndex(where: { ($0["id"] as? String) == cylinderID }) {
            cylinders[i]["remainingCents"] = plan.remainingCents
            if let cost = (cylinders[i]["costCents"] as? NSNumber)?.doubleValue, cost > 0 {
                cylinders[i]["percent"] = ((Double(plan.remainingCents) / cost) * 100).rounded()
            }
            cylinders[i]["closed"] = plan.remainingCents <= 0
            cylinders[i]["settledPeriod"] = doc.per
            docJSON["gasCylinders"] = cylinders
        }

        let logLine = "توزيع غاز الأنبوبة: " + Theme.number(Double(plan.costCents) / 100)
            + " جنيه على " + String(plan.meals.count) + " وجبة، مرحّل "
            + Theme.number(Double(plan.remainingCents) / 100) + " جنيه"
        appendLog(&docJSON, logLine)

        await push(docJSON, expectedVersion: version)
        return error == nil
    }
}
