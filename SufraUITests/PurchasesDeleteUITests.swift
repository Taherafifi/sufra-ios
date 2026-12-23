import XCTest

/// مسار الحذف كامل: يفتح الصف، يحذفه، يتأكد إنه خرج من المشتريات، يلاقيه في السلة، يرجّعه،
/// ويتأكد إنه رجع بنفس قيمه. الديمو فيه صف «شاي» غير مدفوع ومفيش عليه سداد، فالحارس بيسمح بحذفه.
final class PurchasesDeleteUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// الصف اللي بيتحذف: «شاي» — ٢ كيلو بـ١٥٠، غير مدفوع، ومفيش عليه أي سداد.
    private func teaRow(_ app: XCUIApplication) -> XCUIElement {
        app.staticTexts["شاي"].firstMatch
    }

    func testAPurchaseGoesToTheTrashAndComesBack() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")

        guard app.tapTab("المشتريات") else {
            XCTFail("تاب المشتريات مش ظاهر"); return
        }
        let tea = teaRow(app)
        XCTAssertTrue(tea.waitForExistence(timeout: 40), "صف «شاي» مش في السجل")

        // ١) الحذف من الزر الظاهر على الكارت
        let trash = app.buttons["buy.row.delete"].firstMatch
        guard trash.waitForExistence(timeout: 30) else {
            XCTFail("زر الحذف الظاهر مش على الكارت"); return
        }
        XCTAssertTrue(trash.isHittable, "زر الحذف مش بيتلمس")
        trash.tap()

        let confirm = app.buttons["احذف"].firstMatch
        guard confirm.waitForExistence(timeout: 20) else {
            XCTFail("تأكيد الحذف ماطلعش"); return
        }
        confirm.tap()

        // لو الحارس رفض، تنبيه بيقول السبب — والحذف ما اتنفذش
        let alert = app.alerts.firstMatch
        if alert.waitForExistence(timeout: 5) {
            let said = alert.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
            XCTFail("الحذف اترفض: «\(said)» — الصف ده المفروض يعدّي الحارس")
            return
        }
        XCTAssertTrue(tea.waitForNonExistence(timeout: 20),
                      "الصف لسه في المشتريات بعد التأكيد — الحذف ما اتنفذش")

        // ٢) الصف في السلة
        guard app.tapTab("الرئيسية") else {
            XCTFail("تاب الرئيسية مش ظاهر"); return
        }
        let trashTile = app.buttons["home.trash"]
        for _ in 0..<8 where !(trashTile.exists && trashTile.isHittable) {
            app.swipeUp()
        }
        guard trashTile.waitForExistence(timeout: 20) else {
            XCTFail("مربع «سلة المحذوفات» مش موجود في الرئيسية"); return
        }
        trashTile.tap()

        XCTAssertTrue(app.staticTexts["شاي"].firstMatch.waitForExistence(timeout: 30),
                      "الصف مش في السلة بعد الحذف")
        let restore = app.buttons["trash.restore"].firstMatch
        guard restore.waitForExistence(timeout: 20) else {
            XCTFail("زر الاسترجاع مش في السلة"); return
        }
        restore.tap()

        // ٣) رجع في المشتريات بنفس قيمه
        guard app.tapTab("المشتريات") else {
            XCTFail("تاب المشتريات مش ظاهر"); return
        }
        let back = teaRow(app)
        XCTAssertTrue(back.waitForExistence(timeout: 30), "الصف مارجعش للمشتريات بعد الاسترجاع")
        XCTAssertTrue(app.staticTexts["150"].firstMatch.exists
                        || app.staticTexts["١٥٠"].firstMatch.exists,
                      "الصف رجع من غير قيمته (١٥٠)")
    }
}
