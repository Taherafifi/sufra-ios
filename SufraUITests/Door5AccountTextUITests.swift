import XCTest

/// باب ٥: نصوص شاشة «حسابي» المسمّاة في سجل الـ١١٨٥ — كانت «غير مغطى»، والتست ده بيثبت ظهورها.
///
/// القاعدة (seq952-C/D): البند الظاهر في الواجهة مايتحسبش بدليل رقم؛ لازم دليل واجهة.
final class Door5AccountTextUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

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

    /// بيفتح «حسابي» من المزيد. بيرجع nil لو ما وصلش.
    private func openAccount(_ app: XCUIApplication) -> XCUIApplication? {
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        guard app.tapTab("المزيد") else { XCTFail("the المزيد tab is not in the tab bar"); return nil }
        XCTAssertTrue(app.navigationBars["المزيد"].waitForExistence(timeout: 30), "المزيد did not open")
        guard findText(app, "حسابي", swipes: 14) else { XCTFail("«حسابي» مش في المزيد"); return nil }
        app.staticTexts["حسابي"].firstMatch.tap()
        return app
    }

    /// AccountView.swift:27 «الاسم» · :38 «الدور».
    func testTheAccountScreenShowsNameAndRole() {
        guard let app = openAccount(demoOwner()) else { return }
        let door5_592 = findText(app, "الاسم", swipes: 4)
        Door5ItemPrinter.line(file: "AccountView.swift", line: 27, text: "الاسم", ok: door5_592)
        XCTAssertTrue(door5_592,
        "«الاسم» مش على شاشة حسابي (AccountView.swift:27)")
        let door5_593 = findText(app, "الدور", swipes: 4)
        Door5ItemPrinter.line(file: "AccountView.swift", line: 38, text: "الدور", ok: door5_593)
        XCTAssertTrue(door5_593,
        "«الدور» مش على شاشة حسابي (AccountView.swift:38)")
    }

    /// AccountView.swift:109/120 «كشف حسابي».
    func testTheAccountScreenHasTheStatementRow() {
        guard let app = openAccount(demoOwner()) else { return }
        XCTAssertTrue(findText(app, "كشف حسابي", swipes: 8),
                      "«كشف حسابي» مش على شاشة حسابي (AccountView.swift:109/120)")
    }

    /// AccountView.swift:140 «خروج من الحساب».
    func testTheAccountScreenHasSignOut() {
        guard let app = openAccount(demoOwner()) else { return }
        XCTAssertTrue(findText(app, "خروج من الحساب", swipes: 10),
                      "«خروج من الحساب» مش على شاشة حسابي (AccountView.swift:140)")
    }
}
