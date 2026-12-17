import Foundation

/// The two gas rules the database enforces on the document, checked here before the write so a
/// refusal can be a sentence in Arabic with a way out instead of a raw Postgres error.
///
/// The rules, as the server states them: a cylinder's cost must equal what is left in it plus what
/// the meals took out of it, and only one cylinder may be open at a time. The cost rule is checked
/// on the cylinders still in play — an open or waiting one — never on a closed one, whose remainder
/// may have been written to zero on purpose. Nothing here ever writes
/// a difference: a figure that does not add up is named, with the amount and where to settle it,
/// and the man decides.
enum GasGuard {

    struct Break {
        let cylinderID: String
        /// pounds, the way the screens say them
        let cost: Double
        let remaining: Double
        let charged: Double
        /// cost − (remaining + charged): positive when the cylinder is short of its own money
        let difference: Double

        /// The sentence the man reads, ending at the screen that can fix it.
        var text: String {
            let tail = String(cylinderID.suffix(4))
            return "غاز الأنبوبة " + tail + " مش متوازن: تكلفتها " + NumberText.plain(cost)
                + " جنيه، فاضل فيها " + NumberText.plain(remaining)
                + "، والوجبات خدت " + NumberText.plain(charged)
                + " — الفرق " + NumberText.plain(abs(difference)) + " جنيه مش مسجل على حد."
                + " الحل: لو الوجبات اللي خدت الغاز لسه موجودة، افتح «الوجبات» ← «رجّع توزيع الغاز» "
                + "ويرجع للأنبوبة. ولو الوجبات اتأرشفت بقفل الشهر، الفرق ده محتاج قيد تشيله انت من "
                + "«النثريات» بمقدار " + NumberText.plain(abs(difference)) + " جنيه — البرنامج مش هيكتبه عنك."
        }
    }

    private static func number(_ value: Any?) -> Double {
        (value as? NSNumber)?.doubleValue ?? 0
    }

    /// What each cylinder gave up, from the live meals and from the ones the month close archived:
    /// a closed month keeps its charges in `arch`, so leaving them out would report every cylinder
    /// as broken the day after a close.
    static func charged(_ raw: [String: Any]) -> [String: Double] {
        var out: [String: Double] = [:]
        for list in [raw["meals"], raw["arch"]] {
            for meal in (list as? [[String: Any]] ?? []) {
                let id = (meal["gasCylinder"] as? String) ?? ""
                guard !id.isEmpty else { continue }
                out[id, default: 0] += number(meal["gasCents"])
            }
        }
        return out
    }

    /// The cylinders whose figures do not add up. Under half a pound is rounding, not a break.
    static func breaks(_ raw: [String: Any]) -> [Break] {
        let took = charged(raw)
        var out: [Break] = []
        for c in (raw["gasCylinders"] as? [[String: Any]] ?? []) {
            // a closed cylinder is history, not a live account: its remainder may have been written
            // to zero on purpose (GasEngine.zeroed), and refusing that would be a false alarm on a
            // clean book. Only the cylinders that are still in play are checked.
            if (c["closed"] as? Bool) == true { continue }
            let id = (c["id"] as? String) ?? ""
            let cost = number(c["costCents"])
            guard cost > 0.5 else { continue }
            let remaining = number(c["remainingCents"])
            let charged = took[id] ?? 0
            let difference = cost - (remaining + charged)
            guard abs(difference) > 0.5 else { continue }
            out.append(Break(cylinderID: id, cost: cost / 100, remaining: remaining / 100,
                             charged: charged / 100, difference: difference / 100))
        }
        return out
    }

    /// The document with every extra live cylinder parked as waiting. A waiting cylinder keeps its
    /// whole value in the gas balance, so nothing is lost and no money moves; the last one in the
    /// document stays the one in use, which is the one a reversal belongs to.
    static func parked(_ raw: [String: Any]) -> (doc: [String: Any], ids: [String]) {
        var out = raw
        var cylinders = out["gasCylinders"] as? [[String: Any]] ?? []
        var live: [Int] = []
        for (i, c) in cylinders.enumerated() {
            if (c["closed"] as? Bool) != true && (c["waiting"] as? Bool) != true { live.append(i) }
        }
        guard live.count > 1 else { return (out, []) }
        var ids: [String] = []
        for i in live.dropLast() {
            cylinders[i]["waiting"] = true
            ids.append((cylinders[i]["id"] as? String) ?? "")
        }
        out["gasCylinders"] = cylinders
        return (out, ids)
    }

    /// The server's refusal of a gas rule, in Arabic with the figures and the way out, or nil when
    /// the message is not about gas.
    static func refusal(_ message: String, raw: [String: Any]) -> String? {
        if message.contains("gas_conservation") {
            if let hit = breaks(raw).first { return hit.text }
            return "غاز الأنابيب مش متوازن: تكلفة الأنبوبة لازم تساوي اللي فاضل فيها زائد اللي الوجبات خدته. "
                + "افتح «الأنابيب» وشوف الأرقام، أو ارجّع توزيع الغاز من «الوجبات»."
        }
        if message.contains("gas_multiple_open") {
            return "فيه أكتر من أنبوبة مفتوحة في نفس الوقت. افتح «الأنابيب» واقفل اللي خلصت، "
                + "أو استنى دورها — الأنبوبة اللي مستنية دورها بيفضل قيمتها محسوبة."
        }
        return nil
    }
}
