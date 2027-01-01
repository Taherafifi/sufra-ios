import XCTest

/// باب ٥ — شاشة الضباط وشيتاتها (دور المالك، الديمو العادي).
///
/// البنود دي في الشيتات اللي `Door5OfficersUITests` و`Door5OfficerSheetUITests` بيفتحوها أصلاً،
/// بس من غير ما يسجّلوها بالبند. التسجيل هنا بنفس `file:line` بتاع الخريطة.
///
/// **مش مسجّلين هنا** (تاريخهم متغيّر مع يوم التشغيل، فالنص المسجّل في الخريطة بيبقى قديم):
/// :401 «من (2026-12-15)» · :402 «إلى (2026-12-20)» · :452 «داخل الميس من يوم (2026-12-15)» —
/// الديمو بيزح التواريخ على النهاردة (`DemoData.shifted`)، فمطابقة النص بالحرف بتفشل بكرة.
final class Door5GapOfficersSheetsUITests: XCTestCase {

    private func openOfficers(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.officers", title: "الضباط") } catch { return false }
        return app.navigationBars["الضباط"].waitForExistence(timeout: 40)
    }

    /// زرار «تسجيل الإجازة» على شاشة الضباط، وعنوان شيت الإضافة.
    func testTheOfficersScreenAndTheAddSheetRecordTheirLabels() {
        let app = door5DemoOwner()
        guard openOfficers(app) else { return XCTFail("«الضباط» مافتحتش من المزيد") }

        let leave = app.buttons["تسجيل الإجازة"]
        var swipes = 0
        while !leave.exists && swipes < 6 { app.swipeUp(); swipes += 1 }
        door5Record(app, .button, "تسجيل الإجازة", file: "OfficersView.swift", line: 329)

        let add = app.buttons["officers.add"]
        guard add.waitForExistence(timeout: 20) else { return XCTFail("زرار + مش على شاشة الضباط") }
        add.tap()
        guard app.navigationBars["إضافة ضباط"].waitForExistence(timeout: 20) else {
            return XCTFail("شيت «إضافة ضباط» مافتحش")
        }
        door5Record(app, .nav, "إضافة ضباط", file: "OfficersView.swift", line: 362)
        door5Record(app, .text, "اكتب الأسماء، كل اسم في سطر (ولو عايز رقم التليفون اكتبه بعد الاسم بفاصلة)", file: "OfficersView.swift", line: 347)
        app.buttons["إلغاء"].tap()
        door5Finish("الضباط — إضافة")
    }

    /// شيت «تسجيل إجازة»: عنوانه وحقل الملاحظة.
    func testTheLeaveSheetRecordsItsTitleAndNoteField() {
        let app = door5DemoOwner()
        guard openOfficers(app) else { return XCTFail("«الضباط» مافتحتش من المزيد") }

        let leave = app.buttons["تسجيل الإجازة"]
        var swipes = 0
        while !leave.exists && swipes < 6 { app.swipeUp(); swipes += 1 }
        guard leave.waitForExistence(timeout: 10) else { return XCTFail("زرار «تسجيل الإجازة» مش ظاهر") }
        leave.tap()
        guard app.navigationBars["تسجيل إجازة"].waitForExistence(timeout: 20) else {
            return XCTFail("شيت «تسجيل إجازة» مافتحش")
        }
        door5Record(app, .nav, "تسجيل إجازة", file: "OfficersView.swift", line: 408)
        door5Record(app, .text, "ملاحظة (اختياري)", file: "OfficersView.swift", line: 403)
        app.buttons["إلغاء"].firstMatch.tap()
        door5Finish("الضباط — إجازة")
    }

    /// شيت الضابط: التليفون، وجملة «سيبها فاضية لو كان معانا من أول الشهر».
    func testTheOfficerSheetRecordsItsPhoneFieldAndOpeningNote() {
        let app = door5DemoOwner()
        guard openOfficers(app) else { return XCTFail("«الضباط» مافتحتش من المزيد") }

        let cells = app.collectionViews["officers.root"].cells
        let marker = NSPredicate(format: "label BEGINSWITH %@", "المطلوب")
        var row: XCUIElement?
        for i in 0..<min(cells.count, 20) {
            let cell = cells.element(boundBy: i)
            if cell.staticTexts.matching(marker).count > 0 { row = cell; break }
        }
        guard let row = row else { return XCTFail("مالقاش صف ضابط في شاشة الضباط") }
        row.tap()
        guard app.textFields["الاسم"].waitForExistence(timeout: 20) else { return XCTFail("شيت الضابط مافتحش") }

        door5Record(app, .textfield, "التليفون (01...)", file: "OfficersView.swift", line: 450)
        door5Record(app, .text, "سيبها فاضية لو كان معانا من أول الشهر. اللي دخل في نص الشهر نصيبه من النثريات والأكل المدعوم بنسبة أيامه، ووجباته من يوم ما دخل.", file: "OfficersView.swift", line: 456)
        app.buttons["إلغاء"].firstMatch.tap()
        door5Finish("شيت الضابط")
    }
}
