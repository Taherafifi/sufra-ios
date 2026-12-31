import XCTest

/// باب ٥: عناوين شاشات مسمّاة في سجل الـ١١٨٥ — كانت «غير مغطى».
/// العنوان بيتقاس على `navigationBars` بتاع الشاشة نفسها، مش على أي نص متشابه في شاشة تانية.
final class Door5ScreenTitlesUITests: XCTestCase {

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

    /// بيفتح شاشة من صف في المزيد. بيرجع false لو ما وصلش للصف.
    private func openMore(_ app: XCUIApplication, _ row: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        guard findText(app, row, swipes: 14) else { return false }
        app.staticTexts[row].firstMatch.tap()
        return true
    }

    /// PurchasesView.swift:109 — عنوان «المشتريات».
    func testThePurchasesScreenTitle() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        guard app.tapTab("المشتريات") else { return XCTFail("the المشتريات tab is not in the tab bar") }
        XCTAssertTrue(app.navigationBars["المشتريات"].waitForExistence(timeout: 40),
                      "عنوان «المشتريات» مش على الشاشة (PurchasesView.swift:109)")
    }

    /// AccountsView.swift:71 — عنوان «الحساب».
    func testTheAccountStatementScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الحساب") else { return XCTFail("«الحساب» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["الحساب"].waitForExistence(timeout: 40),
                      "عنوان «الحساب» مش على الشاشة (AccountsView.swift:71)")
    }

    /// OfficersView.swift:105 — عنوان «الضباط».
    func testTheOfficersScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الضباط") else { return XCTFail("«الضباط» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["الضباط"].waitForExistence(timeout: 40),
                      "عنوان «الضباط» مش على الشاشة (OfficersView.swift:105)")
    }

    /// MembersView.swift:264 — عنوان «الدعوات والأعضاء».
    func testTheMembersScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الأعضاء") else { return XCTFail("«الأعضاء» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40),
                      "عنوان «الدعوات والأعضاء» مش على الشاشة (MembersView.swift:264)")
    }

    /// AccountsView.swift:220/225/226 — «الضابط» و«مدفوع» و«الصافي» في جدول الحساب.
    func testTheAccountStatementHeaders() {
        let app = demoOwner()
        guard openMore(app, "الحساب") else { return XCTFail("«الحساب» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["الحساب"].waitForExistence(timeout: 40), "الحساب did not open")
        XCTAssertTrue(findText(app, "الضابط", swipes: 6), "«الضابط» مش على شاشة الحساب (AccountsView.swift:220)")
        XCTAssertTrue(findText(app, "مدفوع", swipes: 6), "«مدفوع» مش على شاشة الحساب (AccountsView.swift:225)")
        XCTAssertTrue(findText(app, "الصافي", swipes: 6), "«الصافي» مش على شاشة الحساب (AccountsView.swift:226)")
    }
}
