import XCTest
@testable import Sufra

/// Numbers come from the web app's own phOf(), portions() and kind() over the
/// same fixture the balance tests use.
final class MealEngineTests: XCTestCase {

    private let fixture = """
    {
      "per": 3,
      "officers": [{"id":"o1","name":"محمود"},{"id":"o2","name":"سيد"},{"id":"o3","name":"كريم"}],
      "meals": [
        {"id":"m1","date":"2026-12-15","t":"l","name":"غدا الضباط","total":900,"eaters":["o1","o2","o3"],
         "g":{"n":2,"mode":"c","who":"ضيوف الميس"},"gasShares":[{"id":"o1","cents":450}],
         "ings":[{"n":"لحمة","s":"b","use":2,"p":430},{"n":"أرز","s":"i","q":99,"p":32}]},
        {"id":"m2","date":"2026-12-14","t":"d","name":"عشا","total":400,"sub":true,"eaters":["o1","o2"]},
        {"id":"m3","date":"2026-12-13","t":"b","name":"فطار ضيوف","total":300,"eaters":["o1"],"g":{"n":3,"mode":"f"}},
        {"id":"m4","date":"2026-12-12","t":"l","name":"عزومة","total":200,"eaters":["o2"],"g":{"n":1,"mode":"o","host":"o2"}}
      ]
    }
    """

    private func doc() throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(fixture.utf8))
    }

    func testPerHeadAndPortionsMatchWebApp() throws {
        let d = try doc()
        let rows = MealEngine.rows(d)
        XCTAssertEqual(rows.count, 4)

        let lunch = try XCTUnwrap(rows.first { $0.meal.id == "m1" })
        XCTAssertEqual(lunch.portions, 5, accuracy: 0.001)   // 3 eaters + 2 guests
        XCTAssertEqual(lunch.perHead, 180, accuracy: 0.001)  // 900 / 5

        let dinner = try XCTUnwrap(rows.first { $0.meal.id == "m2" })
        XCTAssertEqual(dinner.perHead, 0, accuracy: 0.001)   // supported meal
        XCTAssertEqual(dinner.portions, 2, accuracy: 0.001)

        let breakfast = try XCTUnwrap(rows.first { $0.meal.id == "m3" })
        XCTAssertEqual(breakfast.portions, 4, accuracy: 0.001) // 1 eater + 3 guests
        XCTAssertEqual(breakfast.perHead, 75, accuracy: 0.001)

        let host = try XCTUnwrap(rows.first { $0.meal.id == "m4" })
        XCTAssertEqual(host.perHead, 100, accuracy: 0.001)
    }

    func testKindLabelsMatchWebApp() throws {
        let d = try doc()
        XCTAssertEqual(MealEngine.kind(try XCTUnwrap(d.meals.first { $0.id == "m1" })), "ميكس")
        XCTAssertEqual(MealEngine.kind(try XCTUnwrap(d.meals.first { $0.id == "m2" })), "تكلفة جاهزة")
        XCTAssertEqual(MealEngine.typeLabel(try XCTUnwrap(d.meals.first { $0.id == "m1" }).t), "غداء")
        XCTAssertEqual(MealEngine.typeLabel("b"), "فطار")
        XCTAssertEqual(MealEngine.typeLabel("d"), "عشاء")
    }

    func testGuestLinesAndCost() throws {
        let d = try doc()
        let lunch = try XCTUnwrap(d.meals.first { $0.id == "m1" })
        XCTAssertTrue(MealEngine.guestLine(lunch).contains("360"))
        XCTAssertEqual(MealEngine.gasCost(lunch), 0, accuracy: 0.001)
        XCTAssertEqual(MealEngine.total(lunch), 900, accuracy: 0.001)

        let breakfast = try XCTUnwrap(d.meals.first { $0.id == "m3" })
        XCTAssertTrue(MealEngine.guestLine(breakfast).contains("225"))
    }

    func testSummaryTotals() throws {
        let s = MealEngine.summary(try doc())
        XCTAssertEqual(s.count, 4)
        XCTAssertEqual(s.cost, 1800, accuracy: 0.001)
        XCTAssertEqual(s.portions, 13, accuracy: 0.001)
        XCTAssertEqual(s.average, 1800.0 / 13.0, accuracy: 0.001)
    }

    func testStockNeedAddsUpPerItemAndSource() throws {
        let d = try doc()
        let lunch = try XCTUnwrap(d.meals.first { $0.id == "m1" })
        let need = MealEngine.stockNeed(lunch)
        XCTAssertEqual(need["b|لحمة"] ?? -1, 2, accuracy: 0.001)
        XCTAssertEqual(need["i|أرز"] ?? -1, 99, accuracy: 0.001)
        XCTAssertEqual(MealEngine.ingredientsLine(lunch), "لحمة 2، أرز 99")
    }
}
