import XCTest
@testable import Sufra

/// Twelve months in a row on the native document: six clean months, then six with an error planted
/// in each. Every month is folded with the engine the close screen uses, so the arithmetic is
/// checked the way the manager runs it — one month on top of the month before — and the audit is
/// asked after every plant whether it caught what was planted.
///
/// Nothing here touches a battalion: the rows come from the demo document, and the fold is the same
/// pure function the close screen calls.
final class MonthYearTests: XCTestCase {

    /// The first day of each of the twelve months and of the month after the last one.
    private let starts = [
        "2026-12-01", "2027-01-01", "2027-02-01", "2027-03-01",
        "2027-04-01", "2027-05-01", "2027-06-01", "2027-07-01",
        "2027-08-01", "2027-09-01", "2027-10-01", "2027-11-01",
        "2027-12-01"
    ]

    /// An error planted in a month, and the audit finding it has to produce.
    private struct Plant {
        let name: String
        let prefix: String
        /// raw, the day the audit is asked about, the period
        let apply: (inout [String: Any], String, Double) -> Void
    }

    private func decode(_ raw: [String: Any]) -> BattalionData? {
        guard let data = try? JSONSerialization.data(withJSONObject: raw) else { return nil }
        return try? JSONDecoder().decode(BattalionData.self, from: data)
    }

    private func day10(_ start: String) -> String { String(start.prefix(8)) + "10" }

    /// The finding ids the audit produced, as their prefixes: «audit:dup:…» reads as «audit:dup».
    private func prefixes(_ findings: [Finding]) -> Set<String> {
        Set(findings.map { f in
            let parts = f.id.split(separator: ":")
            return parts.count >= 2 ? String(parts[0]) + ":" + String(parts[1]) : String(parts[0])
        })
    }

    private func num(_ v: Any?) -> Double {
        if let d = v as? Double { return d }
        if let i = v as? Int { return Double(i) }
        if let n = v as? NSNumber { return n.doubleValue }
        return 0
    }

    func testTwelveMonthsCloseAndTheAuditCatchesEveryPlantedError() throws {
        let base = DemoData.raw()
        let mealRows = base["meals"] as? [[String: Any]] ?? []
        let buyRows = base["buys"] as? [[String: Any]] ?? []
        let spendRows = base["sp"] as? [[String: Any]] ?? []
        let payRows = base["pays"] as? [[String: Any]] ?? []
        let custodyRows = base["cl"] as? [[String: Any]] ?? []
        XCTAssertFalse(mealRows.isEmpty, "the demo document carries no meals to build a month from")
        XCTAssertFalse(buyRows.isEmpty, "the demo document carries no purchases to build a month from")

        // six clean months first, then six with something wrong in each
        let plants: [Plant?] = [
            nil, nil, nil, nil, nil, nil,
            Plant(name: "وجبة من غير آكلين", prefix: "audit:eaters") { raw, d, per in
                guard var meals = raw["meals"] as? [[String: Any]], !meals.isEmpty else { return }
                meals[0]["eaters"] = [String]()
                raw["meals"] = meals
            },
            Plant(name: "وجبة مكررة", prefix: "audit:dup") { raw, d, per in
                guard var meals = raw["meals"] as? [[String: Any]], let first = meals.first else { return }
                var copy = first
                copy["id"] = "dup-\(Int(per))"
                meals.append(copy)
                raw["meals"] = meals
            },
            Plant(name: "مشترى بتاريخ المستقبل", prefix: "audit:future") { raw, d, per in
                guard var buys = raw["buys"] as? [[String: Any]] else { return }
                // the row of the month being closed, not the first row of the year: an old row
                // belongs to a period the audit does not read
                if let i = buys.lastIndex(where: { self.num($0["p"]) == per }) {
                    buys[i]["d"] = "2028-06-01"
                    raw["buys"] = buys
                }
            },
            Plant(name: "مشترى قبل بداية الفترة", prefix: "audit:outperiod") { raw, d, per in
                guard var buys = raw["buys"] as? [[String: Any]] else { return }
                if let i = buys.lastIndex(where: { self.num($0["p"]) == per }) {
                    buys[i]["d"] = "2025-01-05"
                    raw["buys"] = buys
                }
            },
            Plant(name: "سداد زيادة لمورد", prefix: "audit:over") { raw, d, per in
                guard var spends = raw["sp"] as? [[String: Any]] else { return }
                if let i = spends.lastIndex(where: { self.num($0["p"]) == per }) {
                    spends[i]["a"] = 50000.0
                    raw["sp"] = spends
                }
            },
            Plant(name: "عجز في تقفيل الميس", prefix: "audit:count") { raw, d, per in
                // the audit reads the count of the day it is asked about
                raw["days"] = [["d": d, "cnt": 1.0]]
            }
        ]

        var raw = base
        var cleanPrefixes: Set<String>? = nil
        var per = num(base["per"])
        if per == 0 { per = 3 }

        for month in 0..<12 {
            let start = starts[month]
            let today = starts[month + 1]
            let rowDay = day10(start)
            per = per + (month == 0 ? 0 : 1)

            // the month's own rows: the demo's shapes, restamped to this month
            var meals: [[String: Any]] = []
            for (i, row) in mealRows.enumerated() {
                var r = row
                r["id"] = "m\(month)-\(i)"
                r["date"] = rowDay
                r["p"] = per
                // a meal marked for a cylinder the month is not holding would refuse the close
                r["gasCylinder"] = ""
                r["gasCents"] = nil
                meals.append(r)
            }
            var buys: [[String: Any]] = []
            for (i, row) in buyRows.enumerated() {
                var r = row
                r["id"] = "b\(month)-\(i)"
                r["d"] = rowDay
                r["p"] = per
                buys.append(r)
            }
            var spends: [[String: Any]] = []
            for (i, row) in spendRows.enumerated() {
                var r = row
                r["id"] = "sp\(month)-\(i)"
                r["d"] = rowDay
                r["p"] = per
                spends.append(r)
            }
            var pays: [[String: Any]] = []
            for (i, row) in payRows.enumerated() {
                var r = row
                r["id"] = "p\(month)-\(i)"
                r["d"] = rowDay
                r["p"] = per
                pays.append(r)
            }
            var custody: [[String: Any]] = []
            for (i, row) in custodyRows.enumerated() {
                var r = row
                r["d"] = rowDay
                r["p"] = per
                if r["id"] == nil { r["id"] = "cl\(month)-\(i)" }
                custody.append(r)
            }

            // a closed month keeps its purchases, its spends and its custody: the close clears the
            // meals, the payments and the settles only. Replacing them instead of adding to them
            // left the stock draining and the drawer short — a fixture error, not the app's.
            var allBuys = raw["buys"] as? [[String: Any]] ?? []
            allBuys.append(contentsOf: buys)
            var allSpends = raw["sp"] as? [[String: Any]] ?? []
            allSpends.append(contentsOf: spends)
            var allCustody = raw["cl"] as? [[String: Any]] ?? []
            allCustody.append(contentsOf: custody)

            raw["per"] = per
            raw["perStart"] = start
            raw["meals"] = meals
            raw["buys"] = allBuys
            raw["sp"] = allSpends
            raw["pays"] = pays
            raw["cl"] = allCustody
            raw["days"] = [[String: Any]]()
            raw["settle"] = [[String: Any]]()

            if let plant = plants[month] {
                plant.apply(&raw, today, per)
            }

            guard let doc = decode(raw) else {
                XCTFail("شهر \(month + 1): المستند مافكش")
                return
            }

            let findings = AuditEngine.findings(doc, today: today)
            let seen = prefixes(findings)
            if let clean = cleanPrefixes {
                let added = seen.subtracting(clean)
                if let plant = plants[month] {
                    XCTAssertTrue(added.contains(plant.prefix),
                                  "شهر \(month + 1): زرعنا «\(plant.name)» والمراجعة مالقتهوش. اللي طلع: \(added.sorted())")
                } else {
                    XCTAssertTrue(added.isEmpty,
                                  "شهر \(month + 1) المفروض نضيف وطلع فيه: \(added.sorted())")
                }
            } else {
                cleanPrefixes = seen
            }

            let label = "شهر \(month + 1)"
            let record = MonthCloseEngine.monthRecord(doc, label: label, today: today)
            let recordAudit = record["audit"] as? [[String: Any]] ?? []
            XCTAssertEqual(recordAudit.count, findings.count,
                           "شهر \(month + 1): الكارت حفظ \(recordAudit.count) ملاحظة والمراجعة عندها \(findings.count)")
            for key in ["meals", "total", "average", "miscPerMeal", "gasRemaining", "buyGas", "closedAt"] {
                XCTAssertNotNil(record[key], "شهر \(month + 1): الكارت ناقصه \(key)")
            }

            guard let folded = MonthCloseEngine.fold(raw, doc: doc, today: today, label: label) else {
                XCTFail("شهر \(month + 1) اترفض يقفل: \(MonthCloseEngine.closeProblem(doc) ?? "بدون سبب")")
                return
            }
            guard let next = decode(folded) else {
                XCTFail("شهر \(month + 1): المستند بعد القفل مافكش")
                return
            }
            XCTAssertEqual(next.per, doc.per + 1, "شهر \(month + 1): الفترة ماتقدمتش")
            XCTAssertEqual(next.perStart, today, "شهر \(month + 1): بداية الفترة الجديدة غلط")

            let cash0 = num(folded["cash0"])
            let recon = BalanceEngine.recon(next, stockValue: StockEngine.compute(next).totalValue)
            XCTAssertEqual(recon.expectedCash, cash0, accuracy: 0.5,
                           "شهر \(month + 1): الخزنة المرحّلة \(cash0) والكتب بتقول \(recon.expectedCash)")

            print("MONTH \(month + 1) | per \(Int(doc.per)) | meals \(record["meals"] ?? "-") | total \(record["total"] ?? "-") | audit \(findings.count) | carried \(cash0) | planted \(plants[month]?.name ?? "—")")

            raw = folded
        }

        // the year is archived, one card a month
        let months = raw["months"] as? [[String: Any]] ?? []
        XCTAssertEqual(months.count, 12, "الأرشيف ماحفظش ١٢ شهر")
    }
}
