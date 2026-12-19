import XCTest
@testable import Sufra

/// م٢ الران ١ — الوحدات والأسعار والأسماء اللي الشيف بيطابقها.
/// بنود: ٢٢، ٢٣، ٩٠، ٩١، ٩٢، ٩٣.
final class MoneyUnitsBatch1Tests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    // MARK: - ٢٢ — الوحدة اللي مش بتتحول مابترجعش نفس الرقم

    /// كان `convert` بيرجّع الكمية زي ما هي لما الوحدتين مش من نفس النوع أو لما الوحدة مش معروفة،
    /// فـ٣ كراتين بيض كانت بتتحسب ٣ بيضات، وشيكارة رز كانت بتتحسب كيلو.
    func testConvertingBetweenDifferentFamiliesIsRefused() {
        XCTAssertNil(Units.convert(5, from: "كيلو", to: "لتر"), "الوزن مش حجم")
        XCTAssertNil(Units.convert(3, from: "كرتونة", to: "قطعة"), "الأبلكيشن مش عارف الكرتونة كام")
        XCTAssertNil(Units.convert(2, from: "شيكارة", to: "كيلو"), "ولا الشيكارة")
    }

    func testTheSameFamilyStillConverts() {
        XCTAssertEqual(Units.convert(500, from: "جرام", to: "كيلو") ?? -1, 0.5, accuracy: 1e-9)
        XCTAssertEqual(Units.convert(2, from: "كيلو", to: "جرام") ?? -1, 2000, accuracy: 1e-9)
        XCTAssertEqual(Units.convert(3, from: "كرتونة", to: "كرتونة") ?? -1, 3, accuracy: 1e-9)
    }

    /// ٣ كراتين بيض على صنف مخزونه بالقطعة: مابيزيدوش ٣ بيضات في المخزون.
    func testCartonsOfEggsDoNotBecomeEggsInTheStore() throws {
        let d = try doc("""
        {"per":3,
         "ost":[{"n":"بيض","u":"قطعة","q":30,"uv":0.2,"d":"2026-12-01"}],
         "buys":[{"item":"بيض","unit":"كرتونة","qty":3,"total":180,"paid":180,"p":3,"d":"2026-12-02"}]}
        """)
        let line = try XCTUnwrap(StockEngine.compute(d).lines.first { $0.name == "بيض" })
        XCTAssertEqual(line.qty, 30, accuracy: 1e-9, "الكراتين مازادتش كمية الأبلكيشن مش عارف يحسبها")
    }

    // MARK: - ٢٣ — الوحدة اللي الشيف مش عارف حجمها بتتسمّى، مش بتتخمّن

    func testAUnitTheChefCannotSizeIsNamedNotGuessed() throws {
        XCTAssertNil(ChefEngine.toBase("rice", unit: "شيكارة", qty: 5, ratio: 0))
        XCTAssertEqual(ChefEngine.toBase("rice", unit: "كجم", qty: 5, ratio: 0) ?? -1, 5, accuracy: 1e-9,
                       "كجم وحدة معروفة، وكانت بتقع على التخمين")

        let d = try doc("""
        {"per":3,"buys":[{"item":"أرز","unit":"شيكارة","qty":5,"total":1000,"paid":1000,"p":3,"d":"2026-12-02"}]}
        """)
        let store = ChefEngine.store(d)
        XCTAssertEqual(store.available("rice"), 0, accuracy: 1e-9, "٥ شيكارة مش ٢.٥ كيلو")
        XCTAssertEqual(store.unknown, ["أرز"], "الصنف بيتسمّى في «مش داخلة في الاقتراح»")
    }

    // MARK: - ٩١ — سعر المكوّن متوسط موزون، مش آخر سطر

    func testAnIngredientOnTwoLinesCostsTheWeightedAverage() throws {
        let d = try doc("""
        {"per":3,
         "buys":[{"item":"فراخ","unit":"كيلو","qty":10,"total":1000,"paid":1000,"p":3,"d":"2026-12-02"},
                 {"item":"دجاج","unit":"كيلو","qty":10,"total":1400,"paid":1400,"p":3,"d":"2026-12-03"}]}
        """)
        let store = ChefEngine.store(d)
        XCTAssertEqual(store.available("chicken"), 20, accuracy: 1e-6)
        XCTAssertEqual(store.pools["chicken"]?.unitCost ?? 0, 120, accuracy: 1e-6,
                       "١٠٠ و١٤٠ الكيلو متوسطهم ١٢٠، مش سعر آخر سطر")

        var working = store
        let dish = try XCTUnwrap(ChefEngine.recipes.first { $0.name == "فراخ مشوية مع رز" })
        let cooked = ChefEngine.cook(dish, &working, people: 10)
        // 3 kg of chicken at the average 120, and no rice in the store to take
        XCTAssertEqual(cooked.cost, 360, accuracy: 0.01, "تكلفة الوجبة بتتحسب بالمتوسط")
    }

    // MARK: - ٩٢ — المكوّن هو الاسم كله، مش جزء منه

    func testAnIngredientIsTheWholeNameNotPartOfIt() {
        XCTAssertNil(ChefEngine.canon("زيتون"), "الزيتون مش زيت")
        XCTAssertNil(ChefEngine.canon("فول سوداني"), "الفول السوداني مش فول")
        XCTAssertNil(ChefEngine.canon("سكر"))
        XCTAssertEqual(ChefEngine.canon("أرز"), "rice")
        XCTAssertEqual(ChefEngine.canon("الأرز"), "rice", "«ال» في الأول مش صنف تاني")
    }

    // MARK: - ٩٣ — صفوف أول المدة بتتحول لوحدة الصنف

    func testOpeningRowsInDifferentUnitsAreReadInTheItemsUnit() throws {
        let d = try doc("""
        {"per":3,"ost":[{"n":"أرز","u":"جرام","q":500,"uv":0.032,"d":"2026-12-01"},
                        {"n":"أرز","u":"كيلو","q":1,"uv":32,"d":"2026-12-01"}]}
        """)
        let line = try XCTUnwrap(StockEngine.compute(d).lines.first { $0.name == "أرز" })
        XCTAssertEqual(line.qty, 1500, accuracy: 1e-6, "٥٠٠ جرام + كيلو = ١٥٠٠ جرام، مش ٥٠١")
    }

    // MARK: - ٩٠ — القالب بيفتح بالكمية اللي اتشرت

    func testATemplateOpensWithWhatWasBoughtNotWhatWasUsed() {
        let template = MealTemplate(id: "t1", name: "غدا الضباط", type: "l",
                                    ings: [["n": "أرز", "s": "b", "q": 10.0, "use": 8.0, "p": 32.0]],
                                    eaters: ["o1"])
        let fields = TemplateEngine.fields(template)
        XCTAssertEqual(fields.lines.first?.q, NumberText.plain(10),
                       "الفورم بيفتح بالعشرة كيلو اللي اتشرت، مش التمانية اللي اتصرفوا")
    }
}
