import XCTest
@testable import Sufra

/// الوجبة: the numbers and the day it is written with.
///
/// The form wrote what it was given. A meal whose every price was left at zero charged nobody and
/// said nothing; a line with a minus in it took money off the man who ate; and a date holding words
/// dropped the meal out of the month it belongs to. The save refuses all three now, and a meal with
/// real figures still goes in.
final class MealNumbersTests: XCTestCase {

    private func draft(lines: [(String, String, String)] = [], flat: String = "",
                       date: String = "", gas: String = "",
                       eaters: Set<String> = []) -> MealDraft {
        var d = MealDraft()
        d.date = date
        d.flatTotal = flat
        d.gasAmount = gas
        d.eaters = eaters
        d.lines = lines.map { tuple in
            var line = MealDraft.Line()
            line.n = tuple.0
            line.q = tuple.1
            line.p = tuple.2
            return line
        }
        return d
    }

    func testZeroCostWithLinesIsRefused() {
        let problem = MealWriter.problem(draft(lines: [("أرز", "2", "0")]))
        XCTAssertEqual(problem, "تكلفة الوجبة صفر — اكتب سعر المكونات.")
    }

    func testEmptyMealIsRefused() {
        XCTAssertEqual(MealWriter.problem(draft()), "اكتب مكونات الوجبة أو تكلفتها")
    }

    func testNegativePriceIsRefused() {
        let problem = MealWriter.problem(draft(lines: [("أرز", "2", "-32")]))
        XCTAssertEqual(problem, "سعر «أرز» بالسالب. اكتب السعر اللي اتدفع.")
    }

    func testNegativeQuantityIsRefused() {
        let problem = MealWriter.problem(draft(lines: [("أرز", "-2", "32")]))
        XCTAssertEqual(problem, "كمية «أرز» بالسالب. اكتب الكمية اللي اتاكلت.")
    }

    func testJunkDateIsRefused() {
        let junk = MealWriter.problem(draft(flat: "500", date: "أي كلام"))
        XCTAssertEqual(junk, "«أي كلام» مش تاريخ. اكتبه زي 2026-12-18.")

        let slashes = MealWriter.problem(draft(flat: "500", date: "18/12/2026"))
        XCTAssertNotNil(slashes)

        // a day that is not in the calendar
        let impossible = MealWriter.problem(draft(flat: "500", date: "2026-02-31"))
        XCTAssertEqual(impossible, "«2026-02-31» مش يوم موجود في التقويم.")
    }

    /// The refusal is not silence: the same meal with real figures and a real day passes, and the
    /// row it writes carries that day and that cost.
    func testRealMealPassesAndWritesItsFigures() {
        let good = draft(lines: [("أرز", "2", "32")], date: "2026-12-18", eaters: ["o1"])
        XCTAssertNil(MealWriter.problem(good))
        XCTAssertEqual(good.total, 64, accuracy: 0.001)

        let row = MealWriter.row(draft: good, officers: [], per: 3, id: "m1", at: 1_000,
                                 today: "2026-12-20", gasCents: 0, gasCylinderID: "",
                                 gasShares: [])
        XCTAssertEqual(row["date"] as? String, "2026-12-18")
        XCTAssertEqual((row["total"] as? Double) ?? -1, 64, accuracy: 0.001)
        XCTAssertEqual(row["eaters"] as? [String], ["o1"])
    }

    func testEmptyDateIsToday() {
        let today = draft(flat: "500")
        XCTAssertNil(MealWriter.problem(today))
        let row = MealWriter.row(draft: today, officers: [], per: 3, id: "m2", at: 1_000,
                                 today: "2026-12-20", gasCents: 0, gasCylinderID: "",
                                 gasShares: [])
        XCTAssertEqual(row["date"] as? String, "2026-12-20")
    }

    func testFlatCostMealStillPasses() {
        XCTAssertNil(MealWriter.problem(draft(flat: "500", eaters: ["o1"])))
    }

    func testNegativeGasIsRefused() {
        let problem = MealWriter.problem(draft(flat: "500", gas: "-10"))
        XCTAssertEqual(problem, "غاز الوجبة بالسالب.")
    }
}
