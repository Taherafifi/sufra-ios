import XCTest

/// باب ٥: شيت تعديل الضابط (بيترندر لما تدوس على صف ضابط في شاشة الضباط).
/// التنقّل بهيلبرز الريبو، والصف بيتلقى بعلامة «المطلوب» اللي في كل صف ضابط — مش باسم ضابط متوقّع.
final class Door5OfficerSheetUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    private func openOfficers(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.officers", title: "الضباط") } catch { return false }
        return app.navigationBars["الضباط"].waitForExistence(timeout: 20)
    }

    /// أول صف ضابط في القايمة (الصفوف أزرار، وعلامتها سطر «المطلوب …»).
    private func firstOfficerRow(_ app: XCUIApplication) -> XCUIElement? {
        let cells = app.collectionViews["officers.root"].cells
        let marker = NSPredicate(format: "label BEGINSWITH %@", "المطلوب")
        for i in 0..<min(cells.count, 20) {
            let cell = cells.element(boundBy: i)
            if cell.staticTexts.matching(marker).count > 0 { return cell }
        }
        return nil
    }

    /// OfficersView.swift:449 «الاسم» · :471 «حسابه» · :510 «إلغاء» · :512 «حفظ».
    func testTheOfficerSheetShowsFieldsAndButtons() {
        let app = demoOwner()
        XCTAssertTrue(openOfficers(app), "شاشة الضباط مافتحتش")
        guard let row = firstOfficerRow(app) else { return XCTFail("مالقاش صف ضابط في شاشة الضباط") }
        row.tap()
        XCTAssertTrue(app.textFields["الاسم"].waitForExistence(timeout: 20),
                      "حقل «الاسم» مش في شيت الضابط (OfficersView.swift:449)")
        XCTAssertTrue(app.staticTexts["حسابه"].waitForExistence(timeout: 10),
                      "قسم «حسابه» مش في شيت الضابط (OfficersView.swift:471)")
        XCTAssertTrue(app.buttons["إلغاء"].waitForExistence(timeout: 10),
                      "«إلغاء» مش في شيت الضابط (OfficersView.swift:510)")
        XCTAssertTrue(app.buttons["حفظ"].waitForExistence(timeout: 10),
                      "«حفظ» مش في شيت الضابط (OfficersView.swift:512)")
        app.buttons["إلغاء"].firstMatch.tap()
    }

    /// OfficersView.swift:487 «حذفه» · :491 «إلغاء» — تنبيه تأكيد حذف الضابط.
    /// التست بيقفل التنبيه بـ«إلغاء» ومابيحذفش حاجة.
    func testTheOfficerDeleteDialogShowsItsButtons() {
        let app = demoOwner()
        XCTAssertTrue(openOfficers(app), "شاشة الضباط مافتحتش")
        guard let row = firstOfficerRow(app) else { return XCTFail("مالقاش صف ضابط في شاشة الضباط") }
        row.tap()
        XCTAssertTrue(app.textFields["الاسم"].waitForExistence(timeout: 20), "شيت الضابط مافتحش")
        let delete = app.buttons["حذف الضابط"]
        var swipes = 0
        while !delete.exists && swipes < 6 {
            app.swipeUp()
            swipes += 1
            Thread.sleep(forTimeInterval: 0.4)
        }
        guard delete.waitForExistence(timeout: 10) else {
            return XCTFail("زرار «حذف الضابط» مش ظاهر — الضابط عليه موانع حذف في الفيكستشر")
        }
        delete.tap()
        XCTAssertTrue(app.buttons["حذفه"].waitForExistence(timeout: 10),
                      "«حذفه» مش في تنبيه تأكيد الحذف (OfficersView.swift:487)")
        XCTAssertTrue(app.buttons["إلغاء"].waitForExistence(timeout: 10),
                      "«إلغاء» مش في تنبيه تأكيد الحذف (OfficersView.swift:491)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
