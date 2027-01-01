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

    /// بيفتح شاشة من صف في المزيد بالهيلبر الرسمي (openMoreRow) — مش بدوسة على أول نص مطابق.
    private func openMore(_ app: XCUIApplication, _ row: String, id: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow(id, title: row) } catch { return false }
        return true
    }

    /// PurchasesView.swift:109 — عنوان «المشتريات».
    func testThePurchasesScreenTitle() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        guard app.tapTab("المشتريات") else { return XCTFail("the المشتريات tab is not in the tab bar") }
        let door5_89 = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "PurchasesView.swift", line: 109, text: "المشتريات", ok: door5_89)
        XCTAssertTrue(door5_89,
        "عنوان «المشتريات» مش على الشاشة (PurchasesView.swift:109)")
    }

    /// AccountsView.swift:71 — عنوان «الحساب».
    func testTheAccountStatementScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الحساب", id: "more.accounts") else { return XCTFail("«الحساب» مش في المزيد") }
        let door5_329 = app.navigationBars["الحساب"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "AccountsView.swift", line: 71, text: "الحساب", ok: door5_329)
        XCTAssertTrue(door5_329,
        "عنوان «الحساب» مش على الشاشة (AccountsView.swift:71)")
    }

    /// OfficersView.swift:105 — عنوان «الضباط».
    func testTheOfficersScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الضباط", id: "more.officers") else { return XCTFail("«الضباط» مش في المزيد") }
        let door5_414 = app.navigationBars["الضباط"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 105, text: "الضباط", ok: door5_414)
        XCTAssertTrue(door5_414,
        "عنوان «الضباط» مش على الشاشة (OfficersView.swift:105)")
    }

    /// MembersView.swift:264 — عنوان «الدعوات والأعضاء».
    func testTheMembersScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الدعوات والأعضاء", id: "more.members")
        else { return XCTFail("«الدعوات والأعضاء» مش في المزيد") }
        let door5_368 = app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "MembersView.swift", line: 264, text: "الدعوات والأعضاء", ok: door5_368)
        XCTAssertTrue(door5_368,
        "عنوان «الدعوات والأعضاء» مش على الشاشة (MembersView.swift:264)")
    }

}
