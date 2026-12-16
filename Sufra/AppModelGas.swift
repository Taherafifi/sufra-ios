import Foundation

extension AppModel {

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
