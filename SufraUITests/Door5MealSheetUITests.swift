import XCTest

/// باب ٥: شيت إضافة وجبة — القسم والعنوان وأزرار الشيت اللي كانت «غير مغطى» في سجل الـ١١٨٥.
/// التست بيفتح الشيت ويقفله بـ«إلغاء» — مفيش وجبة بتتسجل.
final class Door5MealSheetUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// MealsView.swift:809 قسم «الوجبة» · :812 عنوان «النوع» · :972 «إلغاء» · :975 «سجّل».
    func testTheAddMealSheetShowsItsSectionAndButtons() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        XCTAssertTrue(app.tapTab("الوجبات"), "تاب الوجبات مش في التاب بار")
        let add = app.buttons["meal.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 30), "زرار + مش في شاشة الوجبات")
        add.tap()

        XCTAssertTrue(app.staticTexts["الوجبة"].waitForExistence(timeout: 20),
                      "قسم «الوجبة» مش في شيت إضافة الوجبة (MealsView.swift:809)")
        let kind = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "النوع")).firstMatch
        XCTAssertTrue(kind.waitForExistence(timeout: 10),
                      "عنوان «النوع» مش في شيت إضافة الوجبة (MealsView.swift:812)")
        XCTAssertTrue(app.buttons["إلغاء"].waitForExistence(timeout: 10),
                      "«إلغاء» مش في شيت إضافة الوجبة (MealsView.swift:972)")
        XCTAssertTrue(app.buttons["سجّل"].waitForExistence(timeout: 10),
                      "«سجّل» مش في شيت إضافة الوجبة (MealsView.swift:975)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
