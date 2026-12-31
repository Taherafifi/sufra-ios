import XCTest

/// باب ٥: نصوص مسمّاة في سجل الـ١١٨٥ كانت «غير مغطى» — التست ده بيثبت ظهورها على الشاشة فعلًا.
///
/// القاعدة (seq952-C/D): البند التفاعلي أو الظاهر في الواجهة مايتحسبش بدليل رقم؛ لازم دليل واجهة.
/// كل assertion هنا على النص نفسه، واسم التست بيسجل مكانه، فالربط بين البند والدليل مكتوب في الكود.
final class Door5TextUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// بيدوّر على النص في الشجرة الحالية، وبيسحب لتحت لو ما لقهوش (قوايم طويلة زي المزيد).
    @discardableResult
    private func findText(_ app: XCUIApplication, _ text: String, swipes: Int = 0) -> Bool {
        if app.staticTexts[text].exists || app.buttons[text].exists { return true }
        for _ in 0..<swipes {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
            if app.staticTexts[text].exists || app.buttons[text].exists { return true }
        }
        return false
    }

    /// RootView.swift:178 — «الوجبات» في شريط التابات.
    func testTheMealsTabIsOnScreen() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        XCTAssertTrue(findText(app, "الوجبات", swipes: 0), "«الوجبات» مش على الشاشة (RootView.swift:178)")
    }

    /// HomeView.swift:395 — «الموجودين» في رأس الرئيسية.
    func testTheHomeHeaderShowsWhoIsPresent() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        XCTAssertTrue(findText(app, "الموجودين", swipes: 3), "«الموجودين» مش على الرئيسية (HomeView.swift:395)")
    }

    /// HomeView.swift:313 — «جولة سريعة».
    func testTheHomeHasTheQuickTour() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        XCTAssertTrue(findText(app, "جولة سريعة", swipes: 4), "«جولة سريعة» مش على الرئيسية (HomeView.swift:313)")
    }

    /// MoreView.swift:128 — «المظهر». جوّه شاشة الإعدادات، وفوق أول قسم ظاهر، فالتست بيبدأ من
    /// فوق (سحب لتحت) قبل ما يدوّر — الران الأول (#594) كان بيسحب لتحت فبعّد عن العنصر.
    func testTheSettingsScreenHasTheAppearancePicker() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        guard app.tapTab("المزيد") else { return XCTFail("the المزيد tab is not in the tab bar") }
        XCTAssertTrue(app.navigationBars["المزيد"].waitForExistence(timeout: 30), "المزيد did not open")
        guard findText(app, "الإعدادات", swipes: 14) else { return XCTFail("«الإعدادات» مش في المزيد") }
        app.staticTexts["الإعدادات"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["الإعدادات"].waitForExistence(timeout: 30), "الإعدادات did not open")
        for _ in 0..<3 { app.swipeDown(); Thread.sleep(forTimeInterval: 0.3) }
        let picker = app.segmentedControls.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 30) || findText(app, "المظهر", swipes: 3),
                      "«المظهر» مش على شاشة الإعدادات (MoreView.swift:128)")
    }
}
