import XCTest
@testable import Sufra

/// ١٦١-٤ — سعر صنف صرف بيدخل التكلفة.
///
/// السيناريو (اتكتب قبل الكود): قرار طاهر إن الصرف المجاني بيدخل التكلفة **بصفر** — البضاعة اللي
/// اتشرت بفلوس قيمتها محفوظة لحد ما تتاكل أو تهلك، والنقل للمطبخ ما بيضيّعش القيمة، وهو بيختار
/// مصدر الوجبة بنفسه. المطلوب: سطر مصدره «صرف» ما يضيفش حاجة على تكلفة الوجبة مهما كان السعر
/// المكتوب عليه، وسطر المخزن يفضل بضربه في سعره.
final class IssuedLineCostTests: XCTestCase {

    func testAnIssuedLineCostsNothing() {
        XCTAssertEqual(MealEngine.lineCost(source: "i", qty: 5, price: 40), 0)
        XCTAssertEqual(MealEngine.lineCost(source: "i", qty: 5, price: 0), 0)
    }

    func testAStockLineCostsItsPrice() {
        XCTAssertEqual(MealEngine.lineCost(source: "b", qty: 5, price: 40), 200, accuracy: 0.001)
    }

    func testTheMealTotalIgnoresAnIssuedLinesPrice() {
        // ٥ كيلو رز من المخزن بـ٤٠ + ٣ كيلو رز صرف بسعر مكتوب ٤٠ (غلط) = ٢٠٠ بس
        let stock = MealEngine.lineCost(source: "b", qty: 5, price: 40)
        let issued = MealEngine.lineCost(source: "i", qty: 3, price: 40)
        XCTAssertEqual(stock + issued, 200, accuracy: 0.001)
    }
}
