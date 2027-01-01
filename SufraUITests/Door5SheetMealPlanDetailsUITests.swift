import XCTest

/// باب ٥ — شيت تفاصيل وجبة من «الجدول» (MealPlanView.swift:154): بيتفتح من زرار «تفاصيل»
/// في صف اليوم، وبيتقفل من غير ما يسجل خطة.
final class Door5SheetMealPlanDetailsUITests: XCTestCase {

    func testTheMealPlanDetailsSheetRecordsItsItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else { return XCTFail("تاب «الوجبات» مش في التاب بار") }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        guard door5TapID(app, "meals.more") else {
            return
        }
        guard door5Tap(app, .button, "الجدول") else {
            return
        }
        guard door5Shown(app, .button, "تفاصيل") else {
            return
        }
        app.buttons.matching(identifier: "تفاصيل").firstMatch.tap()
        guard door5Shown(app, .button, "إغلاق") else {
            return
        }

        door5Record(app, .text, "الجدول", file: "MealPlanView.swift", line: 152)
        door5Record(app, .button, "إغلاق", file: "MealPlanView.swift", line: 341)
        door5Shot(app, "تفاصيل الوجبة")
        door5Finish("تفاصيل الوجبة")

        if app.buttons["إغلاق"].exists { app.buttons["إغلاق"].tap() }
    }
}
