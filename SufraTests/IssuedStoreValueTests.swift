import XCTest
@testable import Sufra

/// بند ٢٤: مخزون الصرف. قرار طاهر: الرز اللي اتشرى بفلوس **قيمته محفوظة** لحد ما يتاكل أو يهلك،
/// والنقل للمطبخ **ما بيضيّعش القيمة**، والصرف المجاني بصفر.
///
/// الكمية كانت بتنتقل صح من زمان: تسجيل صرف بيزود `used`، فالمخزون بينزل. اللي كان بيضيع هو
/// **القيمة**: الصرف كان قيمته صفر على طول، فجنيه الرز اللي دخل المطبخ كان بيختفي من قايمة الميس
/// في اللحظة اللي اتصرف فيها.
final class IssuedStoreValueTests: XCTestCase {

    private func raw(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    private func doc(_ raw: [String: Any]) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: JSONSerialization.data(withJSONObject: raw))
    }

    /// ١٠٠ كيلو رز بـ١٠٠٠ جنيه (١٠ للكيلو)، واتصرف منهم ٣٠ للمطبخ — الصرف بيسجّل الكمية في
    /// `used` كمان، وهو اللي بينزّل المخزون.
    private let issued = """
    {"per":3,"cash0":0,
     "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":100,"total":1000,"paid":1000,
              "who":"مورد","p":3,"d":"2026-12-02"}],
     "used":{"أرز":30},
     "iss":[{"id":"i1","item":"أرز","unit":"كيلو","qty":30,"d":"2026-12-05","p":3,"k":"s"}]}
    """

    // MARK: النقل ما بيضيّعش القيمة

    func testTheValueMovesToTheKitchenAndTheTotalDoesNotChange() throws {
        let before = try doc(try raw("""
        {"per":3,"cash0":0,
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":100,"total":1000,"paid":1000,
                  "who":"مورد","p":3,"d":"2026-12-02"}]}
        """))
        XCTAssertEqual(StockEngine.compute(before).totalValue, 1000, accuracy: 0.001)

        let after = try doc(try raw(issued))
        let store = StockEngine.storeLines(after)
        XCTAssertEqual(store.lines.first { $0.name == "أرز" }?.qty ?? -1, 70, accuracy: 0.001,
                       "the rice left the shelf, so the shelf stops showing it")
        XCTAssertEqual(store.totalValue, 700, accuracy: 0.001)

        let kitchen = StockEngine.computeIssued(after)
        XCTAssertEqual(kitchen.lines.first { $0.name == "أرز" }?.qty ?? -1, 30, accuracy: 0.001)
        XCTAssertEqual(kitchen.lines.first { $0.name == "أرز" }?.unitCost ?? -1, 10, accuracy: 0.001,
                       "the kitchen holds what the shelf said they were worth")
        XCTAssertEqual(kitchen.totalValue, 300, accuracy: 0.001)

        XCTAssertEqual(StockEngine.compute(after).totalValue, 1000, accuracy: 0.001,
                       "no pound appears or disappears when the rice moves to the kitchen")
    }

    /// الأكل من المطبخ بيحرّر القيمة اللي فيه، مش بيشتريها تاني: ١٠ كيلو من المطبخ
    /// ← المطبخ ٢٠ (٢٠٠ جنيه)، والمخزن ٧٠٠، والإجمالي ٩٠٠، والوجبة بتكلّف الضباط ١٠٠.
    func testEatingFromTheKitchenReleasesTheValueOnce() throws {
        let json = """
        {"per":3,"cash0":0,
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":100,"total":1000,"paid":1000,
                  "who":"مورد","p":3,"d":"2026-12-02"}],
         "used":{"أرز":30},
         "iss":[{"id":"i1","item":"أرز","unit":"كيلو","qty":30,"d":"2026-12-05","p":3,"k":"s"}],
         "meals":[{"id":"m1","date":"2026-12-06","t":"l","name":"غدا","total":100,
                   "eaters":["o1"],"ings":[{"n":"أرز","s":"i","use":10,"q":10,"p":10}]}]}
        """
        let d = try doc(try raw(json))
        let kitchen = StockEngine.computeIssued(d)
        XCTAssertEqual(kitchen.lines.first { $0.name == "أرز" }?.qty ?? -1, 20, accuracy: 0.001)
        XCTAssertEqual(kitchen.totalValue, 200, accuracy: 0.001)
        XCTAssertEqual(StockEngine.storeLines(d).totalValue, 700, accuracy: 0.001)
        XCTAssertEqual(StockEngine.compute(d).totalValue, 900, accuracy: 0.001,
                       "the 100 the meal ate is the meal's cost, not still sitting in the kitchen")
        let meal = try XCTUnwrap(d.meals.first)
        XCTAssertEqual(meal.total, 100, accuracy: 0.001, "the officers pay for what was eaten, once")
    }

    /// الصنف اللي المخزن ماعرفهوش (جاي هدية أو من بره) بيتصرف بصفر: المطبخ بيشيله، والقيمة
    /// ما بتزيدش.
    func testAFreeIssueIsWorthNothing() throws {
        let json = """
        {"per":3,"cash0":0,
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":100,"total":1000,"paid":1000,
                  "who":"مورد","p":3,"d":"2026-12-02"}],
         "iss":[{"id":"i2","item":"عدس","unit":"كيلو","qty":5,"d":"2026-12-05","p":3,"k":"s"}]}
        """
        let d = try doc(try raw(json))
        let kitchen = StockEngine.computeIssued(d)
        XCTAssertEqual(kitchen.lines.first { $0.name == "عدس" }?.qty ?? -1, 5, accuracy: 0.001)
        XCTAssertEqual(kitchen.lines.first { $0.name == "عدس" }?.unitCost ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(StockEngine.compute(d).totalValue, 1000, accuracy: 0.001,
                       "a free issue adds goods and no money")
    }

    /// الصرف اللي بياخد الصنف كله: المخزون بيخلص، والقيمة كلها بتبقى في المطبخ — مش صفر.
    func testIssuingEverythingLeavesTheWholeValueInTheKitchen() throws {
        let json = """
        {"per":3,"cash0":0,
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":100,"total":1000,"paid":1000,
                  "who":"مورد","p":3,"d":"2026-12-02"}],
         "used":{"أرز":100},
         "iss":[{"id":"i1","item":"أرز","unit":"كيلو","qty":100,"d":"2026-12-05","p":3,"k":"s"}]}
        """
        let d = try doc(try raw(json))
        XCTAssertEqual(StockEngine.storeLines(d).totalValue, 0, accuracy: 0.001)
        XCTAssertEqual(StockEngine.computeIssued(d).totalValue, 1000, accuracy: 0.001)
        XCTAssertEqual(StockEngine.compute(d).totalValue, 1000, accuracy: 0.001,
                       "an empty shelf is not a lost pound")
    }
}
