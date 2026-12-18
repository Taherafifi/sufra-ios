import XCTest
@testable import Sufra

/// The demo's opening record, held against the arithmetic the «بداية الحساب» card does.
///
/// The point is not that the books open — it is that the four figures in the record are the same
/// four the screen would write if the manager typed them: the drawer, the stock and the gas from the
/// engines that feed the card, and the equity equal to the card's own difference for them (item 263).
final class DemoBooksTests: XCTestCase {

    func testTheDemoOpeningIsTheScreensOwnArithmetic() throws {
        let doc = DemoData.doc()
        let books = DemoBooks.opening(doc)

        XCTAssertEqual(books["open"] as? Bool, true, "the demo must arrive with the books open")

        let cash = try XCTUnwrap(books["cash"] as? Double, "no cash figure was written")
        let stock = try XCTUnwrap(books["stock"] as? Double, "no stock figure was written")
        let gas = try XCTUnwrap(books["gas"] as? Double, "no gas figure was written")
        let equity = try XCTUnwrap(books["equity"] as? Double, "no equity figure was written")

        // ١ — the three figures come from the same sources the card reads
        XCTAssertEqual(cash, DemoBooks.rd(FinanceEngine.cash(doc)), accuracy: 0.001,
                       "the cash written is not the drawer the card would read")
        XCTAssertEqual(stock, DemoBooks.rd(StockEngine.compute(doc).totalValue), accuracy: 0.001,
                       "the stock written is not the stock the card would read")
        XCTAssertEqual(gas, DemoBooks.rd(BalanceEngine.gasBalance(doc)), accuracy: 0.001,
                       "the gas written is not the gas the card would read")

        // ٢ — and the equity is the card's difference for exactly those figures, recomputed here
        let gap = OpeningMath.gap(exists: cash + stock + gas,
                                  onPeople: 0, lost: 0,
                                  intoMays: DemoBooks.rd(FinanceEngine.depositsCash(doc)),
                                  supplierDebt: 0)
        XCTAssertEqual(equity, gap, accuracy: 0.011,
                       "the recorded equity is not the difference the card shows for the same figures")

        print("DEMO-BOOKS cash=\(cash) stock=\(stock) gas=\(gas) equity=\(equity) "
              + "deposits=\(DemoBooks.rd(FinanceEngine.depositsCash(doc)))")
    }
}
