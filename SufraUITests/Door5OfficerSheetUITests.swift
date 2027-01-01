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
        let door5_1118 = app.textFields["الاسم"].waitForExistence(timeout: 20)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 449, text: "الاسم", ok: door5_1118)
        XCTAssertTrue(door5_1118,
        "حقل «الاسم» مش في شيت الضابط (OfficersView.swift:449)")
        let door5_1124 = app.staticTexts["حسابه"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 471, text: "حسابه", ok: door5_1124)
        XCTAssertTrue(door5_1124,
        "قسم «حسابه» مش في شيت الضابط (OfficersView.swift:471)")
        let door5_443 = app.buttons["إلغاء"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 510, text: "إلغاء", ok: door5_443)
        XCTAssertTrue(door5_443,
        "«إلغاء» مش في شيت الضابط (OfficersView.swift:510)")
        let door5_444 = app.buttons["حفظ"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 512, text: "حفظ", ok: door5_444)
        XCTAssertTrue(door5_444,
        "«حفظ» مش في شيت الضابط (OfficersView.swift:512)")
        app.buttons["إلغاء"].firstMatch.tap()
    }

    /// OfficersView.swift:487 «حذفه» · :491 «إلغاء» — تنبيه تأكيد حذف الضابط.
    /// الضابط بيتعمل **جوّه التست** (الفيكستشر ما بيتلمسش، لأن كل الأدلة المثبتة واقفة عليه)،
    /// والتست بيقفل التنبيه بـ«إلغاء» فمابيحذفش حاجة.
    func testTheOfficerDeleteDialogShowsItsButtons() {
        let app = demoOwner()
        XCTAssertTrue(openOfficers(app), "شاشة الضباط مافتحتش")

        // ١) ضابط جديد من شيت «إضافة ضباط» — اسم لاتيني عشان الكتابة على السيموليتور تبقى مباشرة.
        let name = "TestOfficer\(Int(Date().timeIntervalSince1970) % 100000)"
        let add = app.buttons["officers.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 20), "زرار + مش على شاشة الضباط")
        add.tap()
        XCTAssertTrue(app.navigationBars["إضافة ضباط"].waitForExistence(timeout: 20), "شيت «إضافة ضباط» مافتحش")
        // الحقل ده `TextEditor` (OfficersView.swift:348) فبيتعرّف كـtextViews، مش textFields.
        let field = app.textViews["officers.add.text"]
        XCTAssertTrue(field.waitForExistence(timeout: 10), "حقل الأسماء مش في شيت الإضافة")
        field.tap()
        field.typeText(name)
        let confirm = app.buttons["officers.add.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "زرار «إضافة» مش في شيت الإضافة")
        confirm.tap()

        // ٢) الضابط الجديد في القايمة (بنسحب لحد ما يبان — القايمة طويلة).
        let row = app.staticTexts[name]
        var swipes = 0
        while !row.exists && swipes < 8 {
            app.swipeUp()
            swipes += 1
            Thread.sleep(forTimeInterval: 0.4)
        }
        guard row.waitForExistence(timeout: 15) else {
            return XCTFail("الضابط الجديد \(name) مش في قايمة الضباط بعد الإضافة")
        }
        row.tap()

        // ٣) شيت الضابط: زرار «حذف الضابط» ظاهر لأنه مالوش موانع.
        XCTAssertTrue(app.textFields["الاسم"].waitForExistence(timeout: 20), "شيت الضابط مافتحش")
        let delete = app.buttons["حذف الضابط"]
        var sheetSwipes = 0
        while !delete.exists && sheetSwipes < 8 {
            app.swipeUp()
            sheetSwipes += 1
            Thread.sleep(forTimeInterval: 0.4)
        }
        XCTAssertTrue(delete.waitForExistence(timeout: 10),
                      "زرار «حذف الضابط» مش ظاهر لضابط جديد من غير موانع — ده عيب شاشة مش عيب تست")
        delete.tap()
        XCTAssertTrue(app.buttons["حذفه"].waitForExistence(timeout: 10),
                      "«حذفه» مش في تنبيه تأكيد الحذف (OfficersView.swift:487)")
        XCTAssertTrue(app.buttons["إلغاء"].waitForExistence(timeout: 10),
                      "«إلغاء» مش في تنبيه تأكيد الحذف (OfficersView.swift:491)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
