import XCTest
@testable import Sufra

/// The expected numbers below were produced by running the web app's own stock()
/// from index.html over this exact fixture, so this test proves the native port
/// agrees with the web app line for line.
final class StockEngineTests: XCTestCase {

    private let fixture = """
    {
      "ost": [
        {"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"},
        {"n":"لحمة","u":"كيلو","q":5,"uv":420,"d":"2026-12-01"}
      ],
      "buys": [
        {"item":"أرز","unit":"كجم","qty":25,"total":800,"d":"2026-12-05"},
        {"item":"لحمة","unit":"كيلو","qty":10,"total":4300,"d":"2026-12-06"},
        {"item":"زيت","unit":"لتر","qty":12,"total":900,"d":"2026-12-04"},
        {"item":"زيت","unit":"مل","qty":500,"total":40,"d":"2026-12-08"},
        {"item":"مكرونة","unit":"قطعه","qty":20,"total":200,"cnt":200,"d":"2026-12-07"},
        {"item":"غاز","unit":"أنبوبة","qty":2,"total":300,"k":"gas","d":"2026-12-02"},
        {"item":"صابون","unit":"قطعه","qty":5,"total":100,"k":"m","d":"2026-12-02"}
      ],
      "used": {"أرز": 3, "زيت": 1},
      "meals": [{"ings":[{"n":"لحمة","s":"b","use":2},{"n":"مكرونة","s":"b","q":4},{"n":"أرز","s":"i","q":99}]}],
      "waste": [{"item":"أرز","qty":0.5,"src":"b"},{"item":"زيت","qty":1,"src":"i"}],
      "adj": {"أرز": 0.5}
    }
    """

    private func computeStock() throws -> StockResult {
        let data = try JSONDecoder().decode(BattalionData.self, from: Data(fixture.utf8))
        return StockEngine.compute(data)
    }

    func testMatchesWebAppNumbers() throws {
        let result = try computeStock()
        let byName = Dictionary(uniqueKeysWithValues: result.lines.map { ($0.name, $0) })

        // Expenses and gas never enter inventory.
        XCTAssertNil(byName["غاز"])
        XCTAssertNil(byName["صابون"])

        // Opening 10 + bought 25 (كجم counted as كيلو) - used 3 - waste 0.5 + count 0.5
        let rice = try XCTUnwrap(byName["أرز"])
        XCTAssertEqual(rice.qty, 32, accuracy: 0.001)
        XCTAssertEqual(rice.unitCost, 32, accuracy: 0.001)
        XCTAssertEqual(rice.value, 1024, accuracy: 0.01)

        // Oldest lot consumed first: 2 kg out of the 420 lot leaves 3 @ 420 + 10 @ 430.
        let meat = try XCTUnwrap(byName["لحمة"])
        XCTAssertEqual(meat.qty, 13, accuracy: 0.001)
        XCTAssertEqual(meat.unitCost, 427.69, accuracy: 0.01)
        XCTAssertEqual(meat.value, 5560, accuracy: 0.01)

        // 500 مل is half a لتر, so the second purchase is priced per لتر at 80.
        let oil = try XCTUnwrap(byName["زيت"])
        XCTAssertEqual(oil.qty, 11.5, accuracy: 0.001)
        XCTAssertEqual(oil.unitCost, 75.22, accuracy: 0.01)
        XCTAssertEqual(oil.value, 865, accuracy: 0.01)

        // 200 pieces over 20 units means 10 pieces per unit.
        let pasta = try XCTUnwrap(byName["مكرونة"])
        XCTAssertEqual(pasta.qty, 16, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(pasta.pieces), 160, accuracy: 0.001)
        XCTAssertEqual(pasta.value, 160, accuracy: 0.01)

        XCTAssertEqual(result.totalValue, 7609, accuracy: 0.01)
    }

    func testIngredientMarkedAsIssuedIsNotCountedTwice() throws {
        // The أرز ingredient in the fixture is marked s = "i" (issued stock), so the
        // 99 in it must not be subtracted from inventory.
        let result = try computeStock()
        let rice = try XCTUnwrap(result.lines.first { $0.name == "أرز" })
        XCTAssertEqual(rice.qty, 32, accuracy: 0.001)
    }

    func testNumberFormattingMatchesWebApp() {
        XCTAssertEqual(Theme.number(1234.5), "1,234.5")
        XCTAssertEqual(Theme.number(0.125), "0.13")
        XCTAssertEqual(Theme.number(0), "0")
    }
}
