import XCTest

/// باب ٥: نصوص شاشة الوجبات المسمّاة في سجل الـ١١٨٥ — كانت «غير مغطى».
/// كل test مستقل، فلو واحد فشل الباقي بيكمّل وبيبان بالاسم أي بند اتغطى وأي بند لأ.
final class Door5MealsTextUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    private func openMeals(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        return app.tapTab("الوجبات")
    }

    /// MealsView.swift:45 — عنوان شاشة «الوجبات».
    func testTheMealsScreenTitle() {
        let app = demoOwner()
        guard openMeals(app) else { return XCTFail("the الوجبات tab is not in the tab bar") }
        XCTAssertTrue(app.navigationBars["الوجبات"].waitForExistence(timeout: 40),
                      "شاشة الوجبات مش مفتوحة بعنوانها (MealsView.swift:45)")
    }

    /// MealsView.swift:831/832 — «مخزن» و«صرف» على شاشة الوجبات.
    func testTheMealsScreenShowsStoreAndSpend() {
        let app = demoOwner()
        guard openMeals(app) else { return XCTFail("the الوجبات tab is not in the tab bar") }
        XCTAssertTrue(app.navigationBars["الوجبات"].waitForExistence(timeout: 40), "الوجبات did not open")
        XCTAssertTrue(app.staticTexts["مخزن"].waitForExistence(timeout: 30),
                      "«مخزن» مش على شاشة الوجبات (MealsView.swift:831)")
        XCTAssertTrue(app.staticTexts["صرف"].waitForExistence(timeout: 30),
                      "«صرف» مش على شاشة الوجبات (MealsView.swift:832)")
    }

    /// MealsView.swift:233 — «تعديل» على شاشة الوجبات.
    func testTheMealsScreenShowsEdit() {
        let app = demoOwner()
        guard openMeals(app) else { return XCTFail("the الوجبات tab is not in the tab bar") }
        XCTAssertTrue(app.navigationBars["الوجبات"].waitForExistence(timeout: 40), "الوجبات did not open")
        XCTAssertTrue(app.staticTexts["تعديل"].waitForExistence(timeout: 30),
                      "«تعديل» مش على شاشة الوجبات (MealsView.swift:233)")
    }
}
