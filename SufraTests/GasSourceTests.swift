import XCTest
@testable import Sufra

/// Gas leaves the drawer once. A cylinder bought in المشتريات is a paid purchase; the
/// manual gas figure in الإعدادات is the same money typed a second time, so it only
/// counts when the period has no cylinder purchase.
final class GasSourceTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let withCylinder = """
    {"per":3,"cash0":1000,"gas":150,
     "buys":[{"item":"غاز","unit":"أنبوبة","qty":2,"total":300,"paid":300,"k":"gas","p":3,"d":"2026-12-15"}]}
    """

    private let manualOnly = """
    {"per":3,"cash0":1000,"gas":150}
    """

    private let cylinderInAnotherPeriod = """
    {"per":3,"cash0":1000,"gas":150,
     "buys":[{"item":"غاز","unit":"أنبوبة","qty":2,"total":300,"paid":300,"k":"gas","p":2,"d":"2026-11-15"}]}
    """

    func testACylinderPurchaseClosesTheManualFigure() throws {
        let r = GasSource.resolve(try doc(withCylinder))
        XCTAssertEqual(r.amount, 0, accuracy: 0.001)
        XCTAssertEqual(r.manualEntry, 150, accuracy: 0.001)
        XCTAssertEqual(r.cylinderPurchases, 1)
        XCTAssertTrue(r.isBlocked)
        XCTAssertTrue(r.blockedReason.contains("المشتريات"))
    }

    func testWithoutACylinderTheManualFigureCounts() throws {
        let r = GasSource.resolve(try doc(manualOnly))
        XCTAssertEqual(r.amount, 150, accuracy: 0.001)
        XCTAssertFalse(r.isBlocked)
        XCTAssertEqual(r.blockedReason, "")
    }

    /// A cylinder from last month belongs to last month's drawer, not this one.
    func testACylinderFromAnotherPeriodDoesNotBlockThisOne() throws {
        let r = GasSource.resolve(try doc(cylinderInAnotherPeriod))
        XCTAssertEqual(r.amount, 150, accuracy: 0.001)
        XCTAssertFalse(r.isBlocked)
    }

    /// The drawer loses the gas money once: 1000 − 300 for the cylinder, and nothing for
    /// the manual figure, instead of 1000 − 300 − 150.
    func testCashChargesGasOnce() throws {
        XCTAssertEqual(FinanceEngine.cash(try doc(withCylinder)), 700, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.cash(try doc(manualOnly)), 850, accuracy: 0.001)
    }

    /// The ledger carries the same single figure, so a printed ledger and the cash line
    /// cannot disagree about gas.
    func testTheLedgerCarriesGasOnce() throws {
        let rows = FinanceEngine.ledgerRows(try doc(withCylinder), today: "2026-12-15")
        let gasRows = rows.filter { $0.t.contains("غاز") }
        XCTAssertEqual(gasRows.count, 1, "the cylinder purchase, and no manual gas row")
        XCTAssertEqual(gasRows.first?.o ?? 0, 300, accuracy: 0.001)
        XCTAssertEqual(rows.last?.bal ?? 0, FinanceEngine.cash(try doc(withCylinder)), accuracy: 0.001)
    }

    /// Gas is a Mays cost, so it is divided over every officer on the books.
    func testGasIsSharedOverEveryOfficerNotOnlyTheMenWhoAte() throws {
        let d = try doc("""
        {"per":3,"gas":150,"officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"]}]}
        """)
        let a = BalanceEngine.accounts(d)
        // 150 over 3 officers, not over the one man who ate
        XCTAssertEqual(a.rate, 50, accuracy: 0.001)
        let kareem = try XCTUnwrap(a.rows.first { $0.officerID == "o3" })
        XCTAssertEqual(kareem.meals, 0, accuracy: 0.001)
        XCTAssertEqual(kareem.nc, 50, accuracy: 0.001, "he carries his share of the gas even though he ate nothing")
        XCTAssertEqual(kareem.share, 50, accuracy: 0.001, "no meal cost, but the gas share is still his")
    }
}
