import XCTest
@testable import Sufra

/// An item name that the store does not hold is refused where it is typed, with the word named and the
/// screen that fixes it — not at the save, where the only sentence left is the database's.
final class ItemNamesTests: XCTestCase {

    private let store = """
    {"per":3,"perStart":"2026-12-01","cash0":1000,"fee":100,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":300,"paid":300,"p":3,"d":"2026-12-02"},
             {"id":"b2","item":"صابون","unit":"قطعه","qty":5,"total":100,"paid":100,"k":"m","p":3,"d":"2026-12-02"}],
     "meals":[{"id":"m1","date":"2026-12-10","t":"l","name":"غدا","total":60,"eaters":["o1"],
               "ings":[{"n":"أرز","s":"b","use":2,"q":2,"p":60}]}]}
    """

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func draft(_ names: [(String, String)]) -> MealDraft {
        var draft = MealDraft()
        draft.lines = names.map { pair in
            var line = MealDraft.Line()
            line.n = pair.0
            line.s = pair.1
            line.q = "1"
            line.p = "10"
            return line
        }
        return draft
    }

    /// A meal of what the store holds passes, and an empty row is not an ingredient.
    func testAMealOfWhatTheStoreHoldsPasses() throws {
        let d = try doc(store)
        XCTAssertNil(ItemNames.missingIngredient(d, draft([("أرز", "b"), ("", "b")])))
        XCTAssertNil(ItemNames.missingIngredient(d, draft([("صابون", "i")])),
                     "an incidental the store bought is a real name too")
    }

    /// A name nobody bought is refused, with the word in the sentence and the screen that brings it in.
    func testANameNobodyBoughtIsRefusedAndNamed() throws {
        let d = try doc(store)
        let why = try XCTUnwrap(ItemNames.missingIngredient(d, draft([("أرز", "b"), ("برغل", "b")])),
                                "برغل is not in the store")
        XCTAssertTrue(why.contains("برغل"), "the sentence names the item: \(why)")
        XCTAssertTrue(why.contains("المشتريات"), "and the screen that brings it in: \(why)")
        XCTAssertTrue(why.contains("المخزن"), "and says where it is not: \(why)")
    }

    /// The two shelves are not the same shelf: food is not an incidental and an incidental is not food.
    func testFoodAndIncidentalsAreSeparateShelves() throws {
        let d = try doc(store)
        XCTAssertNotNil(ItemNames.missingIngredient(d, draft([("صابون", "b")])),
                        "صابون was bought as an incidental, not as food")
        XCTAssertNotNil(ItemNames.missingIngredient(d, draft([("أرز", "i")])),
                        "أرز was bought as food, not as an incidental")
    }
}
