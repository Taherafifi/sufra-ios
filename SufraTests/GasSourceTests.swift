import XCTest
@testable import Sufra

/// Gas leaves the drawer once, and it leaves it as the cylinder bought in المشتريات.
///
/// There used to be a typed monthly gas figure in الإعدادات. He removed the field, because it
/// was ignored whenever a cylinder covered the period, so a number he typed could read as
/// counted when it was not. A document that still carries one is left alone and the figure is
/// treated as gone: not an expense, not a share. That is what these tests pin.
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

    /// The drawer loses the cylinder's 300 and nothing else. The old 150 is not money that left
    /// the box, it is a number in a field that no longer exists.
    func testTheOldManualFigureNeverLeavesTheDrawer() throws {
        XCTAssertEqual(FinanceEngine.cash(try doc(withCylinder)), 700, accuracy: 0.001)
        XCTAssertEqual(FinanceEngine.cash(try doc(manualOnly)), 1000, accuracy: 0.001,
                       "no cylinder and no typed figure: the drawer is untouched")
    }

    /// Nor does it reach an officer. The only gas a man carries is what his own meals drew from
    /// the cylinder.
    func testTheOldManualFigureNeverReachesAnOfficer() throws {
        let d = try doc("""
        {"per":3,"gas":150,"officers":[{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"]}]}
        """)
        let a = BalanceEngine.accounts(d)
        XCTAssertEqual(a.rate, 0, accuracy: 0.001,
                       "nothing equal to share: incidentals are zero, and gas is not a pool")
        XCTAssertEqual(a.rows.reduce(0.0) { $0 + $1.nc }, 0, accuracy: 0.0001)
    }

    /// The ledger carries the cylinder purchase and no manual gas row, so a printed ledger and
    /// the cash line cannot disagree about gas.
    func testTheLedgerCarriesGasOnce() throws {
        let rows = FinanceEngine.ledgerRows(try doc(withCylinder), today: "2026-12-15")
        let gasRows = rows.filter { $0.t.contains("غاز") }
        XCTAssertEqual(gasRows.count, 1, "the cylinder purchase, and no manual gas row")
        XCTAssertEqual(gasRows.first?.o ?? 0, 300, accuracy: 0.001)
        XCTAssertEqual(rows.last?.bal ?? 0, FinanceEngine.cash(try doc(withCylinder)), accuracy: 0.001)
    }

    func testTheLedgerHasNoManualGasRowWithoutACylinder() throws {
        let rows = FinanceEngine.ledgerRows(try doc(manualOnly), today: "2026-12-15")
        XCTAssertFalse(rows.contains { $0.t.contains("غاز") },
                       "no cylinder, and no typed figure left to write down")
    }
}
