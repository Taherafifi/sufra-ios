import XCTest
@testable import Sufra

/// م٢ الران ٢ — كتابة صامتة بتضيع فلوس.
/// بنود: ١٤، ١٥، ١٦، ١٧، ٤٩، ٩٥، ٩٦.
final class MoneyBatch2Tests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private let spendDoc = """
    {"per":3,"sp":[{"id":"s1","who":"مورد اللحوم","a":300,"d":"2026-12-10","p":3},
                   {"id":"s2","who":"مورد الأرز","a":50,"d":"2026-12-11","p":3},
                   {"id":"st1","who":"محمد","a":120,"d":"2026-12-12","p":3,"k":"settle"}]}
    """

    // MARK: - ١٦ — السطر اللي بيتشال هو اللي اتضغط عليه

    func testADeleteThatFindsItsRowTakesItOutAndLogsIt() throws {
        let before = try raw(spendDoc)
        let outcome = SpendEngine.removal(before, id: "s1", label: "سداد مورد اللحوم 300", at: 1000)
        XCTAssertTrue(outcome.removed, "the row was there, so it comes out")
        XCTAssertEqual((outcome.doc["sp"] as? [[String: Any]])?.count, 2)
        XCTAssertEqual((outcome.doc["trash"] as? [[String: Any]])?.count, 1)
        XCTAssertEqual(SpendEngine.deletionLog(removed: outcome.removed, label: "سداد مورد اللحوم 300"),
                       "حذف سداد مورد اللحوم 300")
    }

    /// The bug the screen had: the alert cleared the row before the button ran, so the delete found
    /// nothing, wrote nothing, and the screen still said «تم».
    func testADeleteThatFindsNothingSaysSoAndLogsNothing() throws {
        let before = try raw(spendDoc)
        let outcome = SpendEngine.removal(before, id: "gone", label: "سداد مورد اللحوم 300", at: 1000)
        XCTAssertFalse(outcome.removed, "nothing was taken out")
        XCTAssertEqual((outcome.doc["sp"] as? [[String: Any]])?.count, 3, "the book is untouched")
        XCTAssertNil(outcome.doc["trash"], "nothing went to the bin")
        XCTAssertNil(SpendEngine.deletionLog(removed: outcome.removed, label: "سداد مورد اللحوم 300"),
                     "and the log says nothing happened")
    }

    // MARK: - ٤٩ — سطر التصفية ميتشالش من المصروف

    func testASettleLineIsNotDeletedFromTheSpendScreen() throws {
        let d = try doc(spendDoc)
        let settle = try XCTUnwrap(d.spends.first { $0.id == "st1" })
        let why = try XCTUnwrap(SpendEngine.deleteProblem(settle, currentPeriod: d.per))
        XCTAssertTrue(why.contains("تصفية"), why)
        // and an ordinary line of the same period still deletes, so the rule is about settles only
        let ordinary = try XCTUnwrap(d.spends.first { $0.id == "s1" })
        XCTAssertNil(SpendEngine.deleteProblem(ordinary, currentPeriod: d.per))
    }

    // MARK: - ١٥ — تصفية صافيها صفر مابتتقفلش ومابتقولش «تم»

    private let settleDoc = """
    {"per":3,"settle":[{"id":"st1","o":"o1","n":"محمد","net":120,"d":"2026-12-10","paid":false,"why":"تصفية"}]}
    """

    func testAZeroSettleIsNotClosedAndSaysWhy() throws {
        let before = try raw(settleDoc)
        let outcome = SettleEngine.paidResult(before, settleID: "st1", net: 0, note: nil)
        XCTAssertNil(outcome.doc, "nothing is written")
        let why = try XCTUnwrap(outcome.problem)
        XCTAssertTrue(why.contains("صفر"), why)
        // the settle is still open: no movement, no paid flag
        XCTAssertEqual((before["settle"] as? [[String: Any]])?.first?["paid"] as? Bool, false)
        XCTAssertNil(before["pays"])
        XCTAssertNil(before["sp"])
    }

    func testASettleWithMoneyMovesItAndCloses() throws {
        let before = try raw(settleDoc)
        let outcome = SettleEngine.paidResult(before, settleID: "st1", net: 120, note: nil)
        let after = try XCTUnwrap(outcome.doc)
        XCTAssertNil(outcome.problem)
        XCTAssertEqual((after["pays"] as? [[String: Any]])?.count, 1, "the money moved into his payments")
        XCTAssertEqual((after["pays"] as? [[String: Any]])?.first?["a"] as? Double, 120)
        XCTAssertEqual((after["settle"] as? [[String: Any]])?.first?["paid"] as? Bool, true, "and it is closed")
    }
}
