import Foundation

/// The two gas rules the database enforces on the document, checked here before the write so a
/// refusal can be a sentence in Arabic with a way out instead of a raw Postgres error.
///
/// The rules, as the server states them: a cylinder's cost must equal what is left in it plus what
/// the meals took out of it, and only one cylinder may be open at a time. The cost rule covers every
/// cylinder that carries a cost, closed ones included, and the meals a month close archived still
/// count as charges — the server sees both. Nothing here ever writes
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
            for meal in DocRows.read(list).rows {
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
        for c in DocRows.read(raw, "gasCylinders").rows {
            // every cylinder that carries a cost, closed ones included: that is what the database
            // checks, and an app that exempts a closed one accepts a document the server refuses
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

    /// The document with every extra live cylinder parked as waiting. The database counts a cylinder
    /// as open only when `closed` is not true AND `waiting` is not true, so parking, buying a second
    /// and reopening a stranded one are all states it accepts — a waiting cylinder keeps its whole
    /// value in the gas balance and no money moves.
    ///
    /// Wired into the save (item 27): the screens let him buy a second cylinder while one is still
    /// open, and the server refuses that document as `gas_multiple_open` with no way out on the
    /// screen that caused it. The save parks the extras instead, and says which ones in a sentence.
    /// Nil when the cylinder list holds an entry nobody can read: the list is written whole (item 77ب).
    static func parked(_ raw: [String: Any]) -> (doc: [String: Any], ids: [String])? {
        var out = raw
        guard var cylinders = DocRows.writable(out["gasCylinders"]) else { return nil }
        var live: [Int] = []
        for (i, c) in cylinders.enumerated() {
            if (c["closed"] as? Bool) != true && (c["waiting"] as? Bool) != true { live.append(i) }
        }
        guard live.count > 1 else { return (out, []) }
        // the one in use is the one that was open first: the extra cylinders are the later buys,
        // and they are the ones that wait. Keeping the last live cylinder parked the one the meals
        // were drawing from and started the new one, so a second cylinder became active.
        var ids: [String] = []
        for i in live.dropFirst() {
            cylinders[i]["waiting"] = true
            ids.append((cylinders[i]["id"] as? String) ?? "")
        }
        out["gasCylinders"] = cylinders
        return (out, ids)
    }

    /// The cylinders the meals are still marked on: a meal that names a cylinder and carries no
    /// `gasCents` yet, so the mark is not money until the gas is spread. Parking one of those leaves
    /// a mark pointing at a waiting cylinder, which the database refuses as `gas_unsettled_not_open`.
    static func pending(_ raw: [String: Any]) -> [String: Int] {
        var out: [String: Int] = [:]
        for meal in DocRows.read(raw, "meals").rows {
            let id = (meal["gasCylinder"] as? String) ?? ""
            guard !id.isEmpty, meal["gasCents"] == nil else { continue }
            out[id, default: 0] += 1
        }
        return out
    }

    /// The sentence that says which cylinders are waiting their turn, so parking is never silent.
    static func parkedNote(_ ids: [String]) -> String {
        let names = ids.map { String($0.suffix(4)) }.joined(separator: " · ")
        return "الأنبوبة " + names + " اتسجلت مستنية دورها: قيمتها لسه محسوبة في رصيد الغاز، ومفيش فلوس "
            + "اتحركت. لما اللي شغالة تخلص، افتح «غاز الأنبوبة» وابدأ اللي بعدها."
    }

    /// The sentence for a document that parks a cylinder while meals are still waiting on it, or
    /// that has no active cylinder at all: both are refused by the database as
    /// gas_unsettled_not_open, and both are fixed on the gas screen.
    static func unsettled(_ raw: [String: Any]) -> String {
        let cylinders = DocRows.read(raw, "gasCylinders").rows
        // a meal marked as using a cylinder whose gas has not been spread yet: a mark, not money
        let marked = GasGuard.pending(raw)
        if let parked = cylinders.first(where: {
            (($0["waiting"] as? Bool) == true) && (marked[(($0["id"] as? String) ?? "")] ?? 0) > 0
        }) {
            let id = (parked["id"] as? String) ?? ""
            let count = marked[id] ?? 0
            return "الأنبوبة " + String(id.suffix(4)) + " مستنية دورها وفيها " + String(count)
                + " وجبة متعلّم عليها استخدام الغاز. وزّع الغاز من «غاز الأنبوبة» الأول — التوزيع "
                + "هو اللي بيحوّل العلامة لفلوس على الوجبات — وبعدها الأنبوبة التانية تبدأ دورها."
        }
        let anyActive = cylinders.contains {
            (($0["closed"] as? Bool) != true) && (($0["waiting"] as? Bool) != true)
        }
        if !cylinders.isEmpty && !anyActive {
            return "مفيش أنبوبة شغالة: كل الأنابيب إما مقفولة أو مستنية دورها. افتح «غاز الأنبوبة» "
                + "وابدأ واحدة، أو رجّع الأنبوبة اللي كانت شغالة تاني."
        }
        return "غاز الأنبوبة مش في حالة تسمح بالحفظ: يا فيه أنبوبة مستنية وفيها وجبات لسه ما اتوزّعتش، "
            + "يا مفيش أنبوبة شغالة خالص. افتح «غاز الأنبوبة» وظبّط الدور والتوزيع الأول."
    }

    /// The server's refusal of a gas rule, in Arabic with the figures and the way out, or nil when
    /// the message is not about gas.
    static func refusal(_ message: String, raw: [String: Any]) -> String? {
        if message.contains("gas_conservation") {
            if let hit = breaks(raw).first { return hit.text }
            return "غاز الأنابيب مش متوازن: تكلفة الأنبوبة لازم تساوي اللي فاضل فيها زائد اللي الوجبات خدته. "
                + "افتح «الأنابيب» وشوف الأرقام، أو ارجّع توزيع الغاز من «الوجبات»."
        }
        if message.contains("gas_unsettled_not_open") { return unsettled(raw) }
        if message.contains("gas_multiple_open") {
            return "فيه أكتر من أنبوبة مفتوحة في نفس الوقت. افتح «الأنابيب» واقفل اللي خلصت، "
                + "أو استنى دورها — الأنبوبة اللي مستنية دورها بيفضل قيمتها محسوبة."
        }
        return nil
    }
}
