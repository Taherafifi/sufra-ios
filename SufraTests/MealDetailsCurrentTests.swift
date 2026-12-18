import XCTest
@testable import Sufra

/// ١٤٤ — ورقة تفاصيل الوجبة بتفضل بأرقام الوجبة القديمة بعد التعديل.
///
/// السيناريو (اتكتب قبل الكود): الورقة بتاخد `let meal` (لقطة وقت الفتح)، فتعديل الوجبة من جواها
/// بيسيب الأرقام القديمة على الشاشة. المطلوب: الورقة تقرا الوجبة الحالية من المستند بنفس الـid،
/// ولو الوجبة اتشالت ترجع للقطة.
final class MealDetailsCurrentTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func mealDoc(total: Double) throws -> BattalionData {
        try doc("""
        {"per":3,"cash0":0,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"}],
         "meals":[{"id":"m1","name":"غدا","t":"l","date":"2026-12-10","total":\(total),"sub":false,
                   "eaters":["o1"],"ings":[]}]}
        """)
    }

    func testTheSheetReadsTheMealAsItIsNow() throws {
        let snapshot = try mealDoc(total: 100).meals[0]
        let edited = try mealDoc(total: 250)
        XCTAssertEqual(MealEngine.total(snapshot), 100)
        XCTAssertEqual(MealEngine.total(MealEngine.current(edited, snapshot)), 250,
                       "الورقة لازم تقرا أرقام الوجبة بعد التعديل مش وقت الفتح")
    }

    func testAMealThatIsGoneFallsBackToWhatWasOpened() throws {
        let snapshot = try mealDoc(total: 100).meals[0]
        let without = try doc("""
        {"per":3,"cash0":0,"officers":[{"id":"o1","name":"محمود","ph":"0100"}],"meals":[]}
        """)
        XCTAssertEqual(MealEngine.current(without, snapshot).id, "m1")
        XCTAssertEqual(MealEngine.total(MealEngine.current(without, snapshot)), 100)
    }
}
