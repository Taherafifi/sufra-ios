import Foundation

/// Gas leaves the cylinder and lands on the meal that burned it, and from there on the men who
/// ate that meal. Both sums live here so a screen and the accounts cannot disagree:
///
///  - a cylinder's consumed value is spread over the meals marked as using it, a whole piastre
///    at a time, the odd piastres on the first meals, which is the web app's own order;
///  - a meal's gas is spread over the officers who ate it, and the odd piastre goes to the last
///    of them, the way every other share in this app is split («القرش ده عادي اخر واحد ياخده»).
enum GasEngine {

    struct Plan {
        let cylinderID: String
        /// what is being charged to the meals, in piastres
        let costCents: Int
        /// what the cylinder is left holding, in piastres
        let remainingCents: Int
        /// the meals it is spread over, in the order they are shown
        let meals: [String]
        let base: Int
        let extra: Int
        let error: String

        var ok: Bool { error.isEmpty }

        /// the gas one meal carries, in piastres
        func cents(forMealAt index: Int) -> Int { base + (index < extra ? 1 : 0) }
    }

    /// A meal marked as having used the cylinder, not yet charged for its gas.
    struct Pending: Identifiable {
        let id: String
        let date: String
        let name: String
        let eaters: [String]
    }

    static func pending(_ doc: BattalionData, cylinderID: String) -> [Pending] {
        doc.meals
            .filter { $0.gasCylinder == cylinderID && $0.gasCents == nil }
            .map { Pending(id: $0.id, date: $0.date, name: $0.name, eaters: $0.eaters) }
            .sorted { a, b in
                if a.date == b.date { return a.id < b.id }
                return a.date < b.date
            }
    }

    /// What a distribution would do, before anything is written.
    /// - Parameters:
    ///   - leftInCylinder: what he says is left in the cylinder now, in pounds.
    static func plan(_ doc: BattalionData, cylinderID: String, leftInCylinder: Double) -> Plan {
        func refused(_ why: String) -> Plan {
            Plan(cylinderID: cylinderID, costCents: 0, remainingCents: 0, meals: [],
                 base: 0, extra: 0, error: why)
        }
        guard let cylinder = doc.gasCylinders.first(where: { $0.id == cylinderID }) else {
            return refused("الأنبوبة دي مش موجودة.")
        }
        if cylinder.closed { return refused("الأنبوبة مقفولة، مفيش حاجة تتوزّع منها.") }
        // a cylinder waiting its turn is not in use: nothing comes out of it until it is started,
        // and that is refused here and not only on the screen that offers the button
        if cylinder.waiting { return refused("الأنبوبة دي مستنية دورها، مش شغالة. ابدأها الأول.") }
        let held = Int(cylinder.remainingCents.rounded())
        let left = Int((leftInCylinder * 100).rounded())
        if left < 0 { return refused("الباقي في الأنبوبة مينفعش يبقى بالسالب.") }
        if left > held {
            return refused("الباقي في الأنبوبة دلوقتي "
                           + NumberText.plain(Double(held) / 100) + " جنيه، مش "
                           + NumberText.plain(leftInCylinder) + ".")
        }
        let cost = held - left
        if cost <= 0 {
            return refused("مفيش مبلغ يتوزّع: الباقي اللي كتبته هو نفس الباقي اللي في الأنبوبة. لو الأنبوبة خلصت اكتب صفر.")
        }
        let meals = pending(doc, cylinderID: cylinderID)
        if meals.isEmpty {
            return refused("مفيش وجبات مستنية غاز في الفترة دي. علّم «الوجبة استخدمت غاز» في الوجبة الأول.")
        }
        if meals.contains(where: { $0.eaters.isEmpty }) {
            return refused("فيه وجبة من غير ضباط مسجلين. راجع مين أكل قبل التوزيع.")
        }
        // a share that lands on a man no longer on the roll would leave the cylinder short by
        // money nobody carries, so the whole distribution waits for the attendance to be fixed
        let roll = Set(doc.officers.map { $0.id })
        if meals.contains(where: { $0.eaters.contains { !roll.contains($0) } }) {
            return refused("فيه وجبة فيها ضابط مش على الكشف. راجع مين أكل قبل التوزيع.")
        }
        let count = meals.count
        return Plan(cylinderID: cylinderID, costCents: cost, remainingCents: left,
                    meals: meals.map { $0.id }, base: cost / count, extra: cost % count, error: "")
    }

    /// Why a waiting cylinder cannot be started now, or nil when it can. The web app refuses with
    /// the same sentence while another cylinder is open.
    static func activationProblem(_ doc: BattalionData) -> String? {
        GasSource.active(doc) != nil ? "فيه أنبوبة شغالة. اقفلها على الباقي اللي فيها الأول." : nil
    }

    /// Why the open cylinder cannot be parked on its remainder with the waiting one started, or
    /// nil when both are there to do it.
    static func swapProblem(_ doc: BattalionData) -> String? {
        guard GasSource.active(doc) != nil else { return "مفيش أنبوبة شغالة تقفلها." }
        guard !GasSource.waiting(doc).isEmpty else { return "مفيش أنبوبة مستنية دورها." }
        return nil
    }

    /// What a distribution would put back, or nil when it cannot be taken back. The web app's
    /// gasReverseCheck (index.html:1195) in the same order: the distribution has to belong to the
    /// open period, the cylinder's own settlement too, the cylinder has to be the last one in use,
    /// and every meal it charged has to still be there and still carry its gas.
    struct Reverse {
        let cylinderID: String
        let mealIds: [String]
        /// the piastres the distribution took off the cylinder
        let cents: Double
        let remainingCents: Double
        let percent: Double
    }

    static func reverseCheck(_ doc: BattalionData, cylinderID: String) -> Reverse? {
        guard let cylinder = doc.gasCylinders.first(where: { $0.id == cylinderID }),
              let allocation = cylinder.lastAllocation
        else { return nil }
        // a distribution from a closed month is not reversible: the period has moved on
        guard allocation.period == doc.per, cylinder.settledPeriod == doc.per else { return nil }
        // only the cylinder in use: once another has been started the figures belong to it
        guard doc.gasCylinders.filter({ !$0.waiting }).last?.id == cylinderID else { return nil }
        let meals = allocation.mealIds.compactMap { id in
            doc.meals.first { $0.id == id && $0.gasCylinder == cylinderID && $0.gasCents != nil }
        }
        guard meals.count == allocation.mealIds.count, !allocation.mealIds.isEmpty else { return nil }
        return Reverse(cylinderID: cylinderID,
                       mealIds: allocation.mealIds,
                       cents: allocation.remainingCents - cylinder.remainingCents,
                       remainingCents: allocation.remainingCents,
                       percent: allocation.percent)
    }

    /// A meal's gas over the men who ate it: whole piastres, the odd one on the last of them.    /// A meal's gas over the men who ate it: whole piastres, the odd one on the last of them.
    static func shares(cents: Int, eaters: [String]) -> [(id: String, cents: Int)] {
        let ids = Array(Set(eaters.filter { !$0.isEmpty })).sorted()
        guard !ids.isEmpty else { return [] }
        let base = cents / ids.count
        let leftover = cents % ids.count
        return ids.enumerated().map { index, id in
            (id: id, cents: base + (index == ids.count - 1 ? leftover : 0))
        }
    }
}
