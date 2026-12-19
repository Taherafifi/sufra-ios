import XCTest
@testable import Sufra

/// اقتراح: the chef's arithmetic — the names it recognises, the units it converts, how many men
/// a dish can feed, what it is short of, and a plan that does not repeat a dish inside three days.
final class ChefEngineTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    // MARK: names

    func testNamesAreFoldedBeforeTheyAreMatched() {
        XCTAssertEqual(ChefEngine.normalize("أرز"), "ارز")
        XCTAssertEqual(ChefEngine.normalize("لحمة"), "لحمه")
        XCTAssertEqual(ChefEngine.normalize("مُكرونة"), "مكرونه")
        XCTAssertEqual(ChefEngine.canon("أرز"), "rice")
        XCTAssertEqual(ChefEngine.canon("دجاج"), "chicken")
        XCTAssertEqual(ChefEngine.canon("بتنجان"), "eggp")
        XCTAssertNil(ChefEngine.canon("سكر"), "the chef does not know how to cook with sugar")
    }

    // MARK: units

    func testUnitsAreConvertedToOneBasePerIngredient() {
        XCTAssertEqual(ChefEngine.toBase("rice", unit: "كيلو", qty: 10, ratio: 0) ?? -1, 10, accuracy: 0.001)
        XCTAssertEqual(ChefEngine.toBase("rice", unit: "جرام", qty: 500, ratio: 0) ?? -1, 0.5, accuracy: 0.001)
        // a chicken counted in pieces: four to the kilo, a third of a kilo each
        XCTAssertEqual(ChefEngine.toBase("chicken", unit: "قطعه", qty: 1, ratio: 4) ?? -1, 1.2, accuracy: 0.001)
        // eggs and bread are counted, never weighed
        XCTAssertEqual(ChefEngine.toBase("eggs", unit: "دسته", qty: 1, ratio: 0) ?? -1, 12, accuracy: 0.001)
        XCTAssertEqual(ChefEngine.toBase("bread", unit: "قطعه", qty: 5, ratio: 0) ?? -1, 5, accuracy: 0.001)
    }

    func testAmountsReadInTheStoreLanguage() {
        XCTAssertEqual(ChefEngine.amountText("eggs", 12), "12 قطعة")
        XCTAssertEqual(ChefEngine.amountText("rice", 0.35), "350 جرام")
        XCTAssertEqual(ChefEngine.amountText("chicken", 3), "3 كيلو")
    }

    // MARK: the store

    private let stocked = """
    {"per":3,"cash0":5000,
     "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-02"},
             {"item":"فراخ","unit":"كيلو","qty":3,"total":300,"paid":300,"p":3,"d":"2026-12-03"},
             {"item":"سكر","unit":"كيلو","qty":2,"total":40,"paid":40,"p":3,"d":"2026-12-04"}]}
    """

    func testTheStoreKeepsWhatTheChefKnowsAndNamesWhatItDoesNot() throws {
        let store = ChefEngine.store(try doc(stocked))
        XCTAssertEqual(store.available("rice"), 10, accuracy: 0.001)
        XCTAssertEqual(store.available("chicken"), 3, accuracy: 0.001)
        XCTAssertEqual(store.pools["rice"]?.unitCost ?? 0, 32, accuracy: 0.001)
        XCTAssertEqual(store.unknown, ["سكر"])
    }

    // MARK: servings, shortfalls and cooking

    func testHowManyMenADishFeeds() throws {
        let store = ChefEngine.store(try doc(stocked))
        let dish = try XCTUnwrap(ChefEngine.recipes.first { $0.name == "فراخ مشوية مع رز" })
        // 3 kg of chicken at 0.3 a man is ten men; the rice would stretch to a hundred
        XCTAssertEqual(ChefEngine.servings(dish, store), 10)
    }

    func testWhatADishIsShortOf() throws {
        let store = ChefEngine.store(try doc("""
        {"per":3,"buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-02"}]}
        """))
        let dish = try XCTUnwrap(ChefEngine.recipes.first { $0.name == "فراخ مشوية مع رز" })
        let missing = ChefEngine.missing(dish, store, people: 10)
        XCTAssertEqual(missing.count, 1, "one ingredient short: \(missing)")
        XCTAssertTrue(missing[0].hasPrefix("فراخ"), missing[0])
        XCTAssertEqual(ChefEngine.servings(dish, store), 0)
    }

    /// Cooking takes the free goods first and only what has to be bought costs money; the price
    /// is the store's own unit cost.
    func testCookingCostsOnlyWhatHasToBeBought() throws {
        var store = ChefEngine.store(try doc(stocked))
        let dish = try XCTUnwrap(ChefEngine.recipes.first { $0.name == "فراخ مشوية مع رز" })
        let cooked = ChefEngine.cook(dish, &store, people: 10)
        // 3 kg of chicken at 100 a kilo, 1 kg of rice at 32
        XCTAssertEqual(cooked.cost, 332, accuracy: 0.01)
        XCTAssertEqual(store.available("chicken"), 0, accuracy: 0.001)
        XCTAssertEqual(store.available("rice"), 9, accuracy: 0.001)
        XCTAssertEqual(cooked.used.count, 2)
    }

    // MARK: the plan

    func testThePlanFillsEveryMealItCanAndLeavesTheRestEmpty() throws {
        let store = ChefEngine.store(try doc(stocked))
        let result = ChefEngine.plan(people: 3, days: 2, types: ["l"], start: "2026-12-15", store: store)
        XCTAssertEqual(result.slots.count, 2)
        XCTAssertEqual(result.slots[0].date, "2026-12-15")
        XCTAssertEqual(result.slots[1].date, "2026-12-16")
        XCTAssertNotNil(result.slots[0].recipe)
    }

    /// A dish is not cooked twice inside three days while anything else will do.
    func testADishIsNotRepeatedInsideThreeDays() throws {
        let store = ChefEngine.store(try doc("""
        {"per":3,
         "buys":[{"item":"أرز","unit":"كيلو","qty":10,"total":320,"paid":320,"p":3,"d":"2026-12-02"},
                 {"item":"فراخ","unit":"كيلو","qty":10,"total":1000,"paid":1000,"p":3,"d":"2026-12-02"},
                 {"item":"مكرونة","unit":"كيلو","qty":10,"total":200,"paid":200,"p":3,"d":"2026-12-02"},
                 {"item":"طماطم","unit":"كيلو","qty":10,"total":150,"paid":150,"p":3,"d":"2026-12-02"},
                 {"item":"لحمة","unit":"كيلو","qty":5,"total":2000,"paid":2000,"p":3,"d":"2026-12-02"}]}
        """))
        let result = ChefEngine.plan(people: 3, days: 2, types: ["l"], start: "2026-12-15", store: store)
        let first = try XCTUnwrap(result.slots[0].recipe?.name)
        let second = try XCTUnwrap(result.slots[1].recipe?.name)
        XCTAssertNotEqual(first, second, "two lunches in a row were the same dish: \(first)")
    }

    func testAMealWithNothingInTheStoreSaysSo() throws {
        let store = ChefEngine.store(try doc(#"{"per":3}"#))
        let result = ChefEngine.plan(people: 10, days: 1, types: ["l"], start: "2026-12-15", store: store)
        XCTAssertEqual(result.slots.count, 1)
        XCTAssertNil(result.slots[0].recipe)
    }
}
