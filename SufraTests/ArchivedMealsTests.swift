import XCTest
@testable import Sufra

/// A closed month keeps its meals: the close archives the period's meal rows under `arch`, stamped
/// with the period they belong to, and that stamp is the door into them. These tests pin the door.
final class ArchivedMealsTests: XCTestCase {

    /// Period 4 is open and empty; period 3 sits in the archive with two meals that add up to the
    /// month's own total; an older meal from period 2 is in the same archive and must not appear.
    private let closed = """
    {"per": 4, "cash0": 5000, "perStart": "2027-01-01",
     "officers": [{"id":"o1","name":"محمود","dep":0,"req":750}],
     "meals": [],
     "arch": [
       {"id":"a1","per":3,"p":3,"date":"2026-12-10","t":"l","name":"غدا","total":350,
        "eaters":["o1"],"ings":[{"n":"لحمة","s":"b","use":1,"p":350}]},
       {"id":"a2","per":3,"p":3,"date":"2026-12-12","t":"d","name":"عشا","total":200,
        "eaters":["o1"],"ings":[]},
       {"id":"a3","per":2,"p":2,"date":"2026-11-20","t":"l","name":"غدا","total":100,
        "eaters":["o1"],"ings":[]}
     ],
     "months": [{"id":"m1","label":"ديسمبر","per":3,"meals":2,"total":550,"average":275,
                 "miscPerMeal":0,"approved":false,"audit":[]}]}
    """

    func testAClosedMonthOpensOnItsOwnMeals() throws {
        let meals = MonthCloseEngine.archivedMeals(try rawJSON(closed), per: 3)
        XCTAssertEqual(meals.map { $0.id }.sorted(), ["a1", "a2"], "only the month's own meals")
        XCTAssertEqual(meals.map { $0.per }, [3, 3], "each carries the period it closed in")
    }

    func testTheArchivedMealsAddUpTheWayTheMonthCountedThem() throws {
        let rows = MealEngine.rows(MonthCloseEngine.archivedMeals(try rawJSON(closed), per: 3))
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows.reduce(0.0) { $0 + $1.food }, 550, accuracy: 0.001,
                       "the archive's own total for the month, from the meals themselves")
        XCTAssertEqual(rows.first?.meal.id, "a2", "newest first, the order الوجبات uses")
    }

    func testReadingAClosedMonthWritesNothingBack() throws {
        let raw = try rawJSON(closed)
        _ = MonthCloseEngine.archivedMeals(raw, per: 3)
        XCTAssertEqual((raw["arch"] as? [[String: Any]])?.count, 3, "the archive is untouched")
        let month = try XCTUnwrap((raw["months"] as? [[String: Any]])?.first)
        XCTAssertEqual((month["total"] as? Double) ?? 0, 550, accuracy: 0.001,
                       "and so is the month's own row")
    }

    func testAPeriodWithNoMealsOpensEmpty() throws {
        XCTAssertTrue(MonthCloseEngine.archivedMeals(try rawJSON(closed), per: 9).isEmpty)
    }

    private func rawJSON(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }
}
