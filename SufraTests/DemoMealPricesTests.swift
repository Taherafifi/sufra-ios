import XCTest
@testable import Sufra

/// بيانات الديمو: `p` في السطر هو **سعر الوحدة** (زي ما `MealEngine.lineCost` و`MealWriter` و
/// `StatementDocument` بيفهموه)، وكانت تلات وجبات في الديمو بتحط فيه إجمالي السطر — فسطورها
/// كانت بتجمع ضعف إجماليها، والحارس الجديد كان هيرفض تعديلها للأبد.
@MainActor
final class DemoMealPricesTests: XCTestCase {

    func testEveryDemoMealLinesAddUpToItsTotal() {
        let m = AppModel()
        m.enterDemo(role: "owner")
        XCTAssertFalse(m.doc.meals.isEmpty, "الديمو مفيش فيه وجبات")
        for meal in m.doc.meals {
            let sum = MealEdit.storedLinesTotal(meal)
            XCTAssertEqual(sum, meal.total, accuracy: 0.005,
                           "وجبة \(meal.id) سطورها بتجمع \(sum) وإجماليها \(meal.total)")
        }
    }
}
