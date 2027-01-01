import XCTest

/// باب ٥ — شيت تفاصيل وجبة من «الجدول» (MealPlanView.swift:154): بيتفتح من زرار «تفاصيل»
/// في صف اليوم، وبيتقفل من غير ما يسجل خطة.
final class Door5SheetMealPlanDetailsUITests: XCTestCase {

    func testTheMealPlanDetailsSheetRecordsItsItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الوجبات") else { return XCTFail("تاب «الوجبات» مش في التاب بار") }
        _ = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        guard door5TapID(app, "meals.more") else {
            door5Skip(file: "MealPlanView.swift", line: 152, "قائمة المزيد مش في شاشة الوجبات")
            return
        }
        guard door5Tap(app, .button, "الجدول") else {
            door5Skip(file: "MealPlanView.swift", line: 152, "«الجدول» مش في قائمة الوجبات")
            return
        }
        door5Record(app, .button, "الجدول", file: "MealsView.swift", line: 256)
        guard door5Shown(app, .button, "تفاصيل") else {
            door5Skip(file: "MealPlanView.swift", line: 152, "مفيش يوم عليه وجبة في حالة الديمو، فزرار «تفاصيل» مش ظاهر")
            return
        }
        app.buttons.matching(identifier: "تفاصيل").firstMatch.tap()
        guard door5Shown(app, .button, "إغلاق") else {
            door5Skip(file: "MealPlanView.swift", line: 152, "شيت تفاصيل الوجبة مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .text, "الجدول", file: "MealPlanView.swift", line: 152)
        door5Record(app, .button, "إغلاق", file: "MealPlanView.swift", line: 341)
        door5Shot(app, "تفاصيل الوجبة")
        door5Finish("تفاصيل الوجبة")

        if app.buttons["إغلاق"].exists { app.buttons["إغلاق"].tap() }
    }
}
