import XCTest

/// باب ٥ — شاشة «الجدول» (MealPlanView.swift): تتفتح من قائمة «المزيد» في شاشة الوجبات (`meals.more`)
/// → «الجدول»، والتست بيقفلها ويرجع من غير ما يسجل خطة.
final class Door5SheetMealPlanUITests: XCTestCase {

    func testTheMealPlanScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else { return XCTFail("تاب «الوجبات» مش في التاب بار") }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)

        let more = app.buttons["meals.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 20), "قائمة المزيد مش في شاشة الوجبات")
        more.tap()
        let plan = app.buttons["الجدول"]
        XCTAssertTrue(plan.waitForExistence(timeout: 20), "«الجدول» مش في قائمة الوجبات (MealsView.swift:256)")
        plan.tap()
        XCTAssertTrue(app.staticTexts["الجدول"].waitForExistence(timeout: 30),
                      "شاشة «الجدول» مفتحتش (MealPlanView.swift:152)")

        door5Record(app, .text, "الجدول", file: "MealPlanView.swift", line: 152)
        door5Record(app, .text, "تفاصيل", file: "MealPlanView.swift", line: 116)
        door5Record(app, .button, "سجّل", file: "MealPlanView.swift", line: 131)
        door5Record(app, .text, "الحساب", file: "MealPlanView.swift", line: 280)
        door5Shot(app, "الجدول")
        door5Finish("الجدول")

        app.navigationBars.buttons.firstMatch.tap()
    }
}
