import XCTest
@testable import Sufra

/// الشيف بيملا الصرف المجاني: اللي اتصرف للشيف بيتطبخ ببلاش، والباقي بس هو اللي بيتشترى.
/// بند ٢٤ — الكوميت ٤.
final class ChefFreePoolTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private let book = """
    {"per":3,
     "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"},
            {"n":"فراخ","u":"كيلو","q":3,"uv":100,"d":"2026-12-01"}],
     "iss":[{"k":"s","item":"أرز","unit":"كيلو","qty":2,"d":"2026-12-02","p":3}],
     "used":{"أرز":2}}
    """

    func testTheChefSeesBothShelves() throws {
        let store = ChefEngine.store(try doc(book))
        XCTAssertEqual(store.available("rice"), 10, accuracy: 1e-9, "٨ في المخزون + ٢ في الصرف")
        XCTAssertEqual(store.pools["rice"]?.free ?? -1, 2, accuracy: 1e-9, "الاتنين في الصرف مجانيين")
        XCTAssertEqual(store.pools["rice"]?.paid ?? -1, 8, accuracy: 1e-9)
    }

    func testCookingTakesTheFreeGoodsFirstAndCostsNothing() throws {
        var store = ChefEngine.store(try doc(book))
        let dish = try XCTUnwrap(ChefEngine.recipes.first { $0.name == "كشري" })
        let cooked = ChefEngine.cook(dish, &store, people: 10)
        XCTAssertEqual(store.available("rice"), 9.3, accuracy: 1e-6)
        XCTAssertEqual(store.pools["rice"]?.free ?? -1, 1.3, accuracy: 1e-6)
        XCTAssertEqual(cooked.cost, 0, accuracy: 0.01, "اللي في الصرف مدفوع تمنه خلاص")
    }

    func testWhenTheFreeGoodsRunOutTheStorePriceApplies() throws {
        let store = ChefEngine.store(try doc("""
        {"per":3,
         "ost":[{"n":"أرز","u":"كيلو","q":10,"uv":32,"d":"2026-12-01"}],
         "iss":[{"k":"s","item":"أرز","unit":"كيلو","qty":1,"d":"2026-12-02","p":3}],
         "used":{"أرز":1}}
        """))
        XCTAssertEqual(store.pools["rice"]?.free ?? -1, 1, accuracy: 1e-9)
        XCTAssertEqual(store.pools["rice"]?.unitCost ?? -1, 32, accuracy: 1e-9)
    }
}

/// الخانة اللي بيختار بيها الضابط الرف: الافتراضي من اللي عنده بضاعة فعلاً.
final class MealShelfTests: XCTestCase {

    func testTheShelfStartsOnWhatIsActuallyThere() {
        XCTAssertEqual(MealEngine.defaultShelf(issued: 3, store: 8), "i", "الصرف الأول: مدفوع وممكن يبوظ")
        XCTAssertEqual(MealEngine.defaultShelf(issued: 0, store: 8), "b")
        XCTAssertEqual(MealEngine.defaultShelf(issued: 0, store: 0), "b", "مفيش حاجة، والفورم بيقول كده")
    }

    /// The picker and the note under the line read the two shelves from one place, so the figure he
    /// picks with and the figure he reads are the same number.
    func testBothScreensReadTheShelvesFromOnePlace() throws {
        let doc = try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,
         "buys":[{"item":"أرز","unit":"كيلو","qty":7,"total":224,"paid":224,"d":"2026-12-01","p":3}],
         "iss":[{"k":"f","item":"أرز","unit":"كيلو","qty":3,"p":3,"d":"2026-12-02"}]}
        """.utf8))
        let shelf = MealEngine.shelf(doc, item: "أرز")
        XCTAssertEqual(shelf.issued, 3, accuracy: 0.001)
        XCTAssertEqual(shelf.store, 7, accuracy: 0.001)
        XCTAssertEqual(MealEngine.defaultShelf(issued: shelf.issued, store: shelf.store), "i")
    }
}
