import Foundation

/// What المراقبة will do when the manager approves a fix, said plainly before
/// anything changes. The web app shows the same two things: what it will do, and
/// what will change.
struct MonitorPlan {
    let id: String
    /// the button on the finding, e.g. «شيل العلامة»
    let action: String
    /// one line: what will happen
    let summary: String
    /// rows of «what» → «how much», shown before approving
    let changes: [(String, String)]
    /// the line written to السجل when it runs
    let logLine: String
    /// mutates the raw document in place
    let apply: (inout [String: Any]) -> Void
}

extension MonitorEngine {

    /// The fixes المراقبة can carry out, keyed by finding id. Findings without a
    /// plan are advice only, the same as the web app.
    static func plans(_ doc: BattalionData) -> [String: MonitorPlan] {
        var out: [String: MonitorPlan] = [:]

        // 1. clear a gas tag that belongs to a closed or missing cylinder
        let cylinders = Dictionary(uniqueKeysWithValues: doc.gasCylinders.map { ($0.id, $0) })
        var byCylinder: [String: [Meal]] = [:]
        for m in doc.meals where !m.gasCylinder.isEmpty && m.gasCents == nil {
            let closed = cylinders[m.gasCylinder]?.closed ?? false
            if closed || cylinders[m.gasCylinder] == nil {
                byCylinder[m.gasCylinder, default: []].append(m)
            }
        }
        for (id, meals) in byCylinder {
            let closed = cylinders[id]?.closed ?? false
            let label = closed ? "الأنبوبة #\(String(id.suffix(4))) خلصت"
                               : "الأنبوبة #\(String(id.suffix(4))) مش موجودة في السجل"
            let ids = meals.map { $0.id }
            out["tag:" + id] = MonitorPlan(
                id: "tag:" + id,
                action: "شيل العلامة",
                summary: "هشيل علامة «استخدمت غاز» من \(meals.count) وجبة، لأن \(label).",
                changes: [("الوجبات المتأثرة", "\(meals.count) وجبة"),
                          ("المبلغ اللي هيتغيّر", "صفر جنيه — الوجبات دي ما اتوزّعش عليها غاز أصلًا"),
                          ("رصيد الأنبوبة", "زي ما هو"),
                          ("الرجوع", "من «تراجع عن آخر عملية» فوق")],
                logLine: "شيل علامة الغاز من \(meals.count) وجبة (\(label))",
                apply: { json in
                    guard var meals = json["meals"] as? [[String: Any]] else { return }
                    for i in meals.indices where ids.contains(meals[i]["id"] as? String ?? "") {
                        meals[i].removeValue(forKey: "gasCylinder")
                        meals[i].removeValue(forKey: "gasCents")
                        meals[i].removeValue(forKey: "gasShares")
                    }
                    json["meals"] = meals
                })
        }

        // 2. meals with no money and no ingredients
        let empty = doc.meals.filter { !($0.total > 0.005) && $0.ings.isEmpty }
        if !empty.isEmpty {
            let ids = empty.map { $0.id }
            let total = empty.reduce(0.0) { $0 + $1.total }
            out["noprice0"] = MonitorPlan(
                id: "noprice0",
                action: "احذفها",
                summary: "هحذف \(empty.count) وجبة سعرها صفر ومفيهاش مكونات.",
                changes: [("الوجبات اللي هتتحذف", "\(empty.count)"),
                          ("اللي هيطلع من إجمالي الوجبات", NumberText.plain(total) + " جنيه"),
                          ("الفلوس والخزنة", "زي ما هي"),
                          ("الرجوع", "من «تراجع عن آخر عملية» فوق")],
                logLine: "حذف \(empty.count) وجبة بصفر ومن غير مكونات",
                apply: { json in
                    guard var meals = json["meals"] as? [[String: Any]] else { return }
                    meals.removeAll { ids.contains($0["id"] as? String ?? "") }
                    json["meals"] = meals
                })
        }

        // 3. duplicate meals: keep the first, delete the rest
        var seen = Set<String>()
        var duplicates: [Meal] = []
        for m in doc.meals {
            let key = [m.date, m.t, m.name.trimmingCharacters(in: .whitespaces),
                       String(Int((m.total * 100).rounded())),
                       m.eaters.sorted().joined(separator: "+"),
                       String(m.ings.count)].joined(separator: "|")
            if seen.contains(key) {
                duplicates.append(m)
            } else {
                seen.insert(key)
            }
        }
        if !duplicates.isEmpty {
            let ids = duplicates.map { $0.id }
            let total = duplicates.reduce(0.0) { $0 + $1.total }
            out["dup"] = MonitorPlan(
                id: "dup",
                action: "احذف المكرر",
                summary: "هسيب أول نسخة وأحذف \(duplicates.count) وجبة مكررة.",
                changes: [("الوجبات اللي هتتحذف", "\(duplicates.count)"),
                          ("اللي هيطلع من إجمالي الوجبات", NumberText.plain(total) + " جنيه"),
                          ("النسخة اللي هتفضل", "الأولى زي ما هي"),
                          ("الرجوع", "من «تراجع عن آخر عملية» فوق")],
                logLine: "حذف \(duplicates.count) وجبة مكررة",
                apply: { json in
                    guard var meals = json["meals"] as? [[String: Any]] else { return }
                    meals.removeAll { ids.contains($0["id"] as? String ?? "") }
                    json["meals"] = meals
                })
        }

        return out
    }
}
