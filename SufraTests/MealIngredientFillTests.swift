import XCTest
@testable import Sufra

/// ١٦١ (١) — اختيار الصنف مايملاش سعره ولا وحدته.
///
/// السيناريو (اتكتب قبل الكود): صف المكوّن كان بياخد اسم الصنف بس، والسعر والوحدة بيتكتبوا
/// بالإيد، فالسعر بيتخمّن والوحدة مالهاش أي مكان. المطلوب: المحرك يرجّع سعر وحدة الصنف ووحدته
/// من المخزون، والنموذج يملاهم؛ والصنف اللي مش في المخزون مالهوش سعر مخترع.
final class MealIngredientFillTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private var sample: String {
        """
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "buys":[{"id":"b1","item":"أرز","unit":"كيلو","qty":10,"total":300,"paid":300,"k":"f","per":3,"d":"2026-12-02"}]}
        """
    }

    func testTheItemBringsItsPriceAndItsUnit() throws {
        let d = try doc(sample)
        XCTAssertEqual(MealEngine.unitCost(d, item: "أرز"), 30, accuracy: 0.001)
        XCTAssertEqual(MealEngine.unit(d, item: "أرز"), "كيلو")
    }

    func testAnItemNobodyBoughtHasNoPriceAndNoUnit() throws {
        let d = try doc(sample)
        XCTAssertEqual(MealEngine.unitCost(d, item: "بهارات"), 0, accuracy: 0.001)
        XCTAssertEqual(MealEngine.unit(d, item: "بهارات"), "")
    }
}
