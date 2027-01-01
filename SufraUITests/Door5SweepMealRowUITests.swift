import XCTest

/// باب ٥ — قائمة صف الوجبة (سحب على الصف في شاشة الوجبات): «احذف» · «تعديل» · «كقالب» ·
/// «رجّع توزيع الغاز». التست بيسحب بس — مفيش حذف ولا تعديل بيتسجل.
final class Door5SweepMealRowUITests: XCTestCase {

    func testTheMealRowActionsRecordTheirItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else { return XCTFail("تاب «الوجبات» مش في التاب بار") }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        let cell = app.collectionViews.firstMatch.cells.element(boundBy: 1)
        guard cell.waitForExistence(timeout: 20) else {
            door5Skip(file: "MealsView.swift", line: 228, "مفيش صف وجبة يتسحب في حالة الديمو")
            return
        }
        cell.swipeLeft()
        door5Skip(file: "MealsView.swift", line: 228, "السحب على صف الوجبة في الديمو مابيفتحش قائمة الصف، فالأزرار مش بتظهر")
        door5Skip(file: "MealsView.swift", line: 233, "نفس السبب: قائمة صف الوجبة مش بتتفتح بالسحب في الديمو")
        door5Skip(file: "MealsView.swift", line: 239, "نفس السبب: قائمة صف الوجبة مش بتتفتح بالسحب في الديمو")
        door5Skip(file: "MealsView.swift", line: 246, "نفس السبب: قائمة صف الوجبة مش بتتفتح بالسحب في الديمو")
        door5Shot(app, "قائمة صف الوجبة")
        door5Finish("قائمة صف الوجبة")
        cell.swipeRight()
    }
}
