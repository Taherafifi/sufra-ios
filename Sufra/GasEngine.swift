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
    ///
    /// A cylinder that holds nothing — «أنبوبة صرف», which cost the mess nothing — has no money
    /// to spread, so its plan is a close at zero and not a refusal. It gets its own sentence when
    /// a leftover is typed on it, because «مفيش مبلغ يتوزّع» would read as money that went
    /// missing when nothing was ever charged.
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
        // nothing in it: the meals tagged to it are released and it closes, and no money moves
        if held <= 0 {
            guard left == 0 else {
                return refused("أنبوبة الصرف مجانية ومفيش فيها مبلغ، فمفيش باقي يتكتب فيها. "
                               + "سيبها صفر واقفلها.")
            }
            return Plan(cylinderID: cylinderID, costCents: 0, remainingCents: 0,
                        meals: pending(doc, cylinderID: cylinderID).map { $0.id },
                        base: 0, extra: 0, error: "")
        }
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

    /// Finishes a cylinder that holds nothing: it closes at zero, and every meal tagged to it
    /// loses the gas mark. No figure is written on any meal, so no money moves — there was none
    /// to spread.
    /// Nil when a list it writes holds an entry nobody can read (item 77ب).
    static func finished(_ raw: [String: Any], doc: BattalionData, cylinderID: String) -> [String: Any]? {
        var out = raw
        guard var cylinders = DocRows.writable(out["gasCylinders"]) else { return nil }
        let carriesACost = ((cylinders.first { (($0["id"] as? String) ?? "") == cylinderID }?["costCents"]
            as? NSNumber)?.doubleValue ?? 0) > 0.5
        // the marks come off the meals only when the cylinder never carried money: taking a charge
        // off a meal that a cylinder was paid for would leave that cylinder's figures short of its
        // cost, which is a state the database refuses
        if !carriesACost {
            guard var meals = DocRows.writable(out["meals"]) else { return nil }
            for i in meals.indices where ((meals[i]["gasCylinder"] as? String) ?? "") == cylinderID {
                meals[i]["gasCylinder"] = ""
                meals[i].removeValue(forKey: "gasCents")
                meals[i].removeValue(forKey: "gasShares")
            }
            out["meals"] = meals
        }
        if let i = cylinders.firstIndex(where: { ((($0["id"] as? String) ?? "")) == cylinderID }) {
            cylinders[i]["remainingCents"] = 0
            cylinders[i]["percent"] = 0
            cylinders[i]["closed"] = true
            // a finished cylinder has no distribution to take back
            cylinders[i].removeValue(forKey: "lastAllocation")
            cylinders[i].removeValue(forKey: "settledPeriod")
        }
        out["gasCylinders"] = cylinders
        return out
    }

    /// The swap, the web app's own: the cylinder in use is parked on what is left in it and the
    /// waiting one starts. A cylinder that holds nothing is not parked at zero — parking it would
    /// leave a free cylinder waiting for a turn it never takes — it is finished and closed.
    static func parked(_ raw: [String: Any], doc: BattalionData) -> [String: Any]? {
        guard let open = GasSource.active(doc), let next = GasSource.waiting(doc).first else {
            return nil
        }
        let holdsNothing = open.remainingCents <= 0
        var out: [String: Any]
        if holdsNothing {
            guard let finishedDoc = finished(raw, doc: doc, cylinderID: open.id) else { return nil }
            out = finishedDoc
        } else {
            out = raw
        }
        guard var cylinders = DocRows.writable(out["gasCylinders"]) else { return nil }
        for i in cylinders.indices {
            let id = (cylinders[i]["id"] as? String) ?? ""
            if id == open.id && !holdsNothing { cylinders[i]["waiting"] = true }
            if id == next.id { cylinders[i]["waiting"] = false }
        }
        out["gasCylinders"] = cylinders
        return out
    }

    // MARK: a cylinder closed while it still holds gas

    /// A cylinder marked closed that still holds gas. Its value is left out of
    /// BalanceEngine.gasBalance, so the card, the carried figure and the month record all carry
    /// less than the mess actually has — and they agree with each other while both are short,
    /// which is exactly why it has to be said out loud instead of showing as a tidy zero.
    struct Stranded: Identifiable {
        let id: String
        /// what is still in it, in pounds
        let amount: Double

        /// «أنبوبة مقفولة وفيها باقي — المبلغ ده مش محسوب في المرحّل»
        var text: String {
            "أنبوبة مقفولة وفيها باقي (كود " + String(id.suffix(4)) + "، "
                + NumberText.plain(amount) + " جنيه) — المبلغ ده مش محسوب في المرحّل."
        }

        /// The one way out, and what it does: the remainder goes back into the gas balance and is
        /// counted, and the month close keeps refusing until it is handled.
        var fix: String {
            "افتحها تاني من «غاز الأنبوبة»: الباقي بيرجع لرصيد الغاز ويتحسب في المرحّل، "
                + "وقفل الشهر بيفضل واقف لحد ما تتحل."
        }
    }

    /// Half a piastre of tolerance: a cylinder closed at zero with a rounding crumb in it is not
    /// stranded, and a closed cylinder at exactly zero is simply finished.
    static func stranded(_ doc: BattalionData) -> [Stranded] {
        doc.gasCylinders
            .filter { $0.closed && $0.remainingCents > 0.5 }
            .map { Stranded(id: $0.id, amount: $0.remainingCents / 100) }
    }

    /// What the close screen says about them, or nil when nothing is stranded.
    static func strandedProblem(_ doc: BattalionData) -> String? {
        let list = stranded(doc)
        guard let first = list.first else { return nil }
        if list.count == 1 { return first.text + " " + first.fix }
        let total = list.reduce(0.0) { $0 + $1.amount }
        return String(list.count) + " أنبوبة مقفولة وفيها باقي (" + NumberText.plain(total)
            + " جنيه) — المبلغ ده مش محسوب في المرحّل. " + first.fix
    }

    /// Opens a stranded cylinder again so what is left in it counts in the gas balance and in the
    /// carried figure. If another cylinder is in use it comes back as one waiting its turn, which
    /// still counts its value.
    /// Nil when the cylinder list holds an entry nobody can read (item 77ب).
    static func reopened(_ raw: [String: Any], doc: BattalionData, cylinderID: String) -> [String: Any]? {
        var out = raw
        guard var cylinders = DocRows.writable(out["gasCylinders"]) else { return nil }
        let anotherOpen = doc.gasCylinders.contains {
            $0.id != cylinderID && !$0.closed && !$0.waiting
        }
        if let i = cylinders.firstIndex(where: { (($0["id"] as? String) ?? "") == cylinderID }) {
            cylinders[i]["closed"] = false
            cylinders[i]["waiting"] = anotherOpen
        }
        out["gasCylinders"] = cylinders
        return out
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

    /// What a reversal changes on the document, and what it took off the cylinder.
    struct Reversed {
        let doc: [String: Any]
        /// the piastres the distribution had put on the meals, for the log line
        let cents: Double
    }

    /// The document with one distribution taken back: the meals lose their gas, the cylinder gets
    /// its remainder and percentage back and opens again. Nil when the reversal is not allowed.
    ///
    /// The statements' marks are left exactly as they are. The gas share moves the figures on the
    /// officers who ate those meals, and a mark whose figures moved stops counting by itself
    /// (StatementsEngine.fingerprint); clearing the whole map, the way this used to, told every
    /// officer in the mess that his statement was unsent because one cylinder was reversed.
    static func reversed(_ raw: [String: Any], doc: BattalionData, cylinderID: String) -> Reversed? {
        guard let reverse = reverseCheck(doc, cylinderID: cylinderID) else { return nil }
        var out = raw
        var meals = out["meals"] as? [[String: Any]] ?? []
        for i in meals.indices where reverse.mealIds.contains((meals[i]["id"] as? String) ?? "") {
            meals[i].removeValue(forKey: "gasCents")
            meals[i].removeValue(forKey: "gasShares")
        }
        out["meals"] = meals
        var cylinders = out["gasCylinders"] as? [[String: Any]] ?? []
        if let i = cylinders.firstIndex(where: { ($0["id"] as? String) == cylinderID }) {
            cylinders[i]["remainingCents"] = reverse.remainingCents
            cylinders[i]["percent"] = reverse.percent
            cylinders[i]["closed"] = false
            cylinders[i].removeValue(forKey: "settledPeriod")
            cylinders[i].removeValue(forKey: "lastAllocation")
            out["gasCylinders"] = cylinders
        }
        return Reversed(doc: out, cents: reverse.cents)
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

extension GasEngine {

    /// The sentence the confirmation says before «الأنبوبة خلصت» writes: what is about to be charged
    /// to the meals, and to how many. It moves the whole remaining value in one tap, so the tap asks
    /// first and names the figure.
    static func emptyConfirmation(_ doc: BattalionData, cylinderID: String) -> String {
        let plan = plan(doc, cylinderID: cylinderID, leftInCylinder: 0)
        guard plan.ok else {
            // the plan cannot run as it stands: still name what the cylinder is holding, so the
            // press is on a figure and not on a sentence
            let held = doc.gasCylinders.first { $0.id == cylinderID }?.remainingCents ?? 0
            return "الأنبوبة هتتقفل، واللي فيها (" + NumberText.plain(held / 100)
                + " جنيه) هيتوزّع على الوجبات. متأكد؟"
        }
        return "الأنبوبة هتتقفل، وهيتوزّع " + NumberText.plain(Double(plan.costCents) / 100)
            + " جنيه على " + String(plan.meals.count) + " وجبة. مش هينفع يتراجع من هنا."
    }

    /// And before «إلغاء التوزيع» takes it back off them.
    static func reverseConfirmation(_ r: Reverse) -> String {
        "هيترجّع " + NumberText.plain(r.cents / 100) + " جنيه للأنبوبة، وهيتشالوا من "
            + String(r.mealIds.count) + " وجبة. متأكد؟"
    }
}
