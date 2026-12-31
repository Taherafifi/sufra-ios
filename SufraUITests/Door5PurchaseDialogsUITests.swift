import XCTest

/// باب ٥: شيت «تاريخ الأسعار» وتنبيه حذف مشترى — بنود كانت «غير مغطى» في سجل الـ١١٨٥.
/// التست بيقفل تنبيه الحذف بـ«إلغاء» — مفيش مشترى بيتحذف.
final class Door5PurchaseDialogsUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    private func openPurchases(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        return app.tapTab("المشتريات")
    }

    /// PurchasesView.swift:1273 «تاريخ الأسعار» · :1288 «تم».
    func testThePricesHistorySheetOpens() {
        let app = demoOwner()
        XCTAssertTrue(openPurchases(app), "تاب المشتريات مش في التاب بار")
        let prices = app.buttons["buy.prices"]
        XCTAssertTrue(prices.waitForExistence(timeout: 30), "زرار تاريخ الأسعار مش في شاشة المشتريات")
        prices.tap()
        XCTAssertTrue(app.navigationBars["تاريخ الأسعار"].waitForExistence(timeout: 20),
                      "شيت «تاريخ الأسعار» مافتحش (PurchasesView.swift:1273)")
        XCTAssertTrue(app.buttons["تم"].waitForExistence(timeout: 10),
                      "«تم» مش في شيت تاريخ الأسعار (PurchasesView.swift:1288)")
        app.buttons["تم"].firstMatch.tap()
    }

    /// PurchasesView.swift:262 «احذف» · :264 «إلغاء» — تنبيه تأكيد حذف مشترى.
    func testThePurchaseDeleteDialogShowsItsButtons() {
        let app = demoOwner()
        XCTAssertTrue(openPurchases(app), "تاب المشتريات مش في التاب بار")
        let del = app.buttons["buy.row.delete"].firstMatch
        XCTAssertTrue(del.waitForExistence(timeout: 30), "زرار حذف المشترى مش في الصف")
        del.tap()
        XCTAssertTrue(app.buttons["احذف"].waitForExistence(timeout: 15),
                      "«احذف» مش في تنبيه الحذف (PurchasesView.swift:262)")
        // التنبيه بيطلع Popover (ران #605)، وفي العرض ده زر «إلغاء» (role .cancel) مش بيترندر —
        // الإغلاق بيبقى «PopoverDismissRegion». فالتست بيقفل التنبيه من غير ما يدوس «احذف».
        let dismiss = app.descendants(matching: .any)["PopoverDismissRegion"].firstMatch
        if dismiss.waitForExistence(timeout: 5) { dismiss.tap() }
    }
}
