import XCTest
@testable import Sufra

/// الصرف: goods out of the store with no money moving.
final class IssueEngineTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let fixture = """
    {"per":3,
     "iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3,"d":"2026-12-02"},
            {"k":"f","item":"أرز","unit":"كيلو","qty":5,"p":3,"d":"2026-12-10"},
            {"k":"m","item":"صابون","unit":"قطعة","qty":6,"p":3,"d":"2026-12-05"},
            {"k":"f","item":"سكر","unit":"كيلو","qty":4,"p":2,"d":"2026-11-20"}],
     "adjI":{"أرز":1.5},
     "meals":[{"date":"2026-12-15","name":"غدا","total":300,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"i","use":6},{"n":"صابون","s":"i","use":2}]}]}
    """

    func testBalanceIsIssuedMinusWhatTheMealsTook() throws {
        let d = try doc(fixture)
        let rice = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "أرز" })
        XCTAssertEqual(rice.issued, 15, accuracy: 0.001)
        XCTAssertEqual(rice.usedInMeals, 6, accuracy: 0.001)
        XCTAssertEqual(rice.balance, 9, accuracy: 0.001)
        XCTAssertEqual(rice.counted, 1.5, accuracy: 0.001)
        XCTAssertEqual(rice.actual, 10.5, accuracy: 0.001, "الفعلي = الرصيد + الجرد")
        XCTAssertFalse(rice.isEmpty)
    }

    /// A close never deletes an issue row, so an item issued last month is still in the kitchen.
    /// Reading only this period used to drop it, and the balance vanished from every screen the
    /// day the month closed.
    func testAnItemFromAnotherPeriodStaysInTheBalance() throws {
        let d = try doc(fixture)
        let sugar = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "سكر" })
        XCTAssertEqual(sugar.issued, 4, accuracy: 0.001)
        XCTAssertEqual(sugar.balance, 4, accuracy: 0.001)
        XCTAssertEqual(IssueEngine.balance(d, item: "سكر"), 4, accuracy: 0.001)
    }

    func testAnIssuedItemIsListedEvenBeforeAnyMealUsesIt() throws {
        let d = try doc(fixture)
        let soap = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "صابون" })
        XCTAssertEqual(soap.issued, 6, accuracy: 0.001)
        XCTAssertEqual(soap.usedInMeals, 2, accuracy: 0.001)
        XCTAssertEqual(soap.balance, 4, accuracy: 0.001)
    }

    /// An item the meals used but nobody issued still shows — and the shelf does not go negative:
    /// what was eaten over the issue is kept as `overUsed` and the balance stops at zero. It used to
    /// read -3, a shelf holding less than nothing.
    func testAnItemTheMealsUsedButNobodyIssuedStillShows() throws {
        let d = try doc("""
        {"per":3,"meals":[{"date":"2026-12-15","name":"غدا","total":100,"eaters":["o1"],
          "ings":[{"n":"عدس","s":"i","use":3}]}]}
        """)
        let lentils = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "عدس" })
        XCTAssertEqual(lentils.issued, 0, accuracy: 0.001)
        XCTAssertEqual(lentils.usedInMeals, 3, accuracy: 0.001)
        XCTAssertEqual(lentils.balance, 0, accuracy: 0.001)
        XCTAssertEqual(lentils.overUsed, 3, accuracy: 0.001)
    }

    func testStockIngredientsDoNotTouchTheIssueBalance() throws {
        let d = try doc("""
        {"per":3,"iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":10,"p":3}],
         "meals":[{"date":"2026-12-15","name":"غدا","total":100,"eaters":["o1"],
           "ings":[{"n":"أرز","s":"b","use":4}]}]}
        """)
        let rice = try XCTUnwrap(IssueEngine.rows(d).first { $0.item == "أرز" })
        XCTAssertEqual(rice.usedInMeals, 0, accuracy: 0.001, "it came from stock, not from صرف")
        XCTAssertEqual(rice.balance, 10, accuracy: 0.001)
    }

    func testKindsReadTheWayTheScreenShowsThem() throws {
        XCTAssertEqual(IssueEngine.kindLabel("f"), "أكل")
        XCTAssertEqual(IssueEngine.kindLabel("m"), "نثريات")
        XCTAssertEqual(IssueEngine.kindLabel("mm"), "نثريات على الوجبة")
        XCTAssertEqual(IssueEngine.kindLabel("gas"), "أنبوبة غاز من الصرف")
    }

    func testTheKitchenIsOfferedWhatItUsedLast() throws {
        let d = try doc(fixture)
        XCTAssertEqual(IssueEngine.recentItems(d), ["صابون", "أرز"])
        XCTAssertEqual(IssueEngine.recentItems(d, limit: 1), ["صابون"])
    }
}
