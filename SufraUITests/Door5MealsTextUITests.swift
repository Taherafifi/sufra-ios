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
        let door5_216 = app.navigationBars["الوجبات"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 45, text: "الوجبات", ok: door5_216)
        XCTAssertTrue(door5_216,
        "شاشة الوجبات مش مفتوحة بعنوانها (MealsView.swift:45)")
    }

    /// MealsView.swift:831/832 — «مخزن» و«صرف». مش على الشاشة الأولى: دول جوّه شيت «وجبة جديدة»
    /// اللي بيفتحه زر +، فالران الأول (#594) فشل لأنه كان بيدوّر عليهم في القايمة نفسها.
    func testTheNewMealSheetShowsStoreAndSpend() {
        let app = demoOwner()
        guard openMeals(app) else { return XCTFail("the الوجبات tab is not in the tab bar") }
        XCTAssertTrue(app.navigationBars["الوجبات"].waitForExistence(timeout: 40), "الوجبات did not open")
        let plus = app.buttons.matching(NSPredicate(format: "label == %@", "إضافة")).firstMatch
        if plus.waitForExistence(timeout: 15) {
            plus.tap()
        } else {
            // زر + في الشريط العلوي مالوش ليبل نصي؛ بندوس أول زر في شريط التنقّل.
            let barButtons = app.navigationBars["الوجبات"].buttons
            guard barButtons.count > 0 else { return XCTFail("مفيش زر إضافة على شاشة الوجبات") }
            barButtons.element(boundBy: barButtons.count - 1).tap()
        }
        XCTAssertTrue(app.staticTexts["مخزن"].waitForExistence(timeout: 40),
                      "«مخزن» مش في شيت الوجبة الجديدة (MealsView.swift:831)")
        XCTAssertTrue(app.staticTexts["صرف"].waitForExistence(timeout: 40),
                      "«صرف» مش في شيت الوجبة الجديدة (MealsView.swift:832)")
    }

    /// MealsView.swift:233 — «تعديل». بيظهر بعد ما تفتح وجبة محفوظة، مش على القايمة نفسها؛
    /// الران الأول (#594) فشل لأنه كان بيدوّر عليه من غير ما يفتح وجبة.
    func testTheSavedMealOpensWithEdit() {
        let app = demoOwner()
        guard openMeals(app) else { return XCTFail("the الوجبات tab is not in the tab bar") }
        XCTAssertTrue(app.navigationBars["الوجبات"].waitForExistence(timeout: 40), "الوجبات did not open")
        let cells = app.cells
        guard cells.count > 0 else { return XCTFail("مفيش وجبة محفوظة على شاشة الوجبات") }
        cells.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["تعديل"].waitForExistence(timeout: 40),
                      "«تعديل» مش بعد فتح وجبة محفوظة (MealsView.swift:233)")
    }
}
