import XCTest

/// باب ٥: أزرار شاشة الضباط وشيتاتها — بنود كانت «غير مغطى» في سجل الـ١١٨٥.
/// كل تست بيدخل من هيلبرز الريبو (`tapTab` و`openMoreRow`)، ومابيدوسش على أي نص متشابه من بره الشاشة.
final class Door5OfficersUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// الضباط من المزيد بالهيلبر الرسمي — بترجع بعد ما شريط تنقل «الضباط» يبان.
    private func openOfficers(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.officers", title: "الضباط") } catch { return false }
        return app.navigationBars["الضباط"].waitForExistence(timeout: 20)
    }

    /// OfficersView.swift:366 «إلغاء» و:369 «إضافة» — أزرار شيت «إضافة ضباط».
    func testTheAddOfficersSheetShowsItsButtons() {
        let app = demoOwner()
        XCTAssertTrue(openOfficers(app), "شاشة الضباط مافتحتش")
        let add = app.buttons["officers.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 20), "زرار + مش على شاشة الضباط")
        add.tap()
        XCTAssertTrue(app.navigationBars["إضافة ضباط"].waitForExistence(timeout: 20),
                      "شيت «إضافة ضباط» مافتحش")
        let door5_430 = app.buttons["إلغاء"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 366, text: "إلغاء", ok: door5_430)
        XCTAssertTrue(door5_430,
                      "زرار «إلغاء» مش في شيت إضافة الضباط (OfficersView.swift:366)")
        let door5_431 = app.buttons["إضافة"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 369, text: "إضافة", ok: door5_431)
        XCTAssertTrue(door5_431,
                      "زرار «إضافة» مش في شيت إضافة الضباط (OfficersView.swift:369)")
        app.buttons["إلغاء"].tap()
    }

    /// OfficersView.swift:1113 «الضابط» · :432 «اختار» · :434 «إلغاء» · :435 «حفظ» — شيت «تسجيل إجازة».
    func testTheLeaveSheetShowsPickerAndButtons() {
        let app = demoOwner()
        XCTAssertTrue(openOfficers(app), "شاشة الضباط مافتحتش")
        let leave = app.buttons["تسجيل الإجازة"]
        var swipes = 0
        while !leave.exists && swipes < 6 {
            app.swipeUp()
            swipes += 1
            Thread.sleep(forTimeInterval: 0.4)
        }
        XCTAssertTrue(leave.waitForExistence(timeout: 10), "زرار «تسجيل الإجازة» مش في شاشة الضباط")
        leave.tap()
        XCTAssertTrue(app.navigationBars["تسجيل إجازة"].waitForExistence(timeout: 20),
                      "شيت «تسجيل إجازة» مافتحش")
        let door5_1113 = app.staticTexts["الضابط"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 395, text: "الضابط", ok: door5_1113)
        XCTAssertTrue(door5_1113,
                      "عنوان الحقل «الضابط» مش في شيت الإجازة (OfficersView.swift:1113)")
        // البيكر بيترندر زرار لابله «الضابط، اختار» (شجرة الوصول في ران #599)، فبنشيك على النص جوّاه.
        let door5_432 = app.staticTexts["اختار"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 396, text: "اختار", ok: door5_432)
        XCTAssertTrue(door5_432,
                      "«اختار» مش في بيكر الضابط (OfficersView.swift:432)")
        let door5_434 = app.buttons["إلغاء"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 411, text: "إلغاء", ok: door5_434)
        XCTAssertTrue(door5_434,
                      "«إلغاء» مش في شيت الإجازة (OfficersView.swift:434)")
        let door5_435 = app.buttons["حفظ"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "OfficersView.swift", line: 413, text: "حفظ", ok: door5_435)
        XCTAssertTrue(door5_435,
                      "«حفظ» مش في شيت الإجازة (OfficersView.swift:435)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
