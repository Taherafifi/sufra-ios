import XCTest

/// باب ٥ — الحوارات التلاتة في «بداية الحساب» (OpenBooksView.swift): فتح الحساب، الفتح من صفر،
/// والشهر التجريبي. كل واحد بيتقفل بـ«إلغاء» — مفيش حساب بيتفتح ومفيش شهر بيتتملى.
final class Door5SheetOpenBooksUITests: XCTestCase {

    private func openBooks(_ app: XCUIApplication) -> Bool {
        guard door5OpenMore(app, "بداية الحساب", id: "more.openbooks") else { return false }
        return app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40)
    }

    func testTheOpenAccountDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard openBooks(app) else { return XCTFail("«بداية الحساب» مش في المزيد") }
        guard door5Tap(app, .button, "افتح الحساب") else {
            return
        }
        guard door5Shown(app, .contains, "افتح الحساب؟") else {
            return
        }
        door5Record(app, .contains, "افتح الحساب؟", file: "OpenBooksView.swift", line: 238)
        door5Record(app, .button, "افتح الحساب", file: "OpenBooksView.swift", line: 239)
        // «إلغاء» في `confirmationDialog` (sheet) — البحث بـ`.any` زي بند ١٢٤.
        door5Record(app, .any, "إلغاء", file: "OpenBooksView.swift", line: 240)
        door5Shot(app, "افتح الحساب؟")
        door5Finish("افتح الحساب؟")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }

    func testTheOpenFromZeroDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard openBooks(app) else { return XCTFail("«بداية الحساب» مش في المزيد") }
        guard door5Tap(app, .button, "افتح من صفر (مفيش أرصدة قديمة)") else {
            return
        }
        guard door5Shown(app, .contains, "افتح الحساب من صفر؟") else {
            return
        }
        door5Record(app, .contains, "افتح من صفر (مفيش أرصدة قديمة)", file: "OpenBooksView.swift", line: 244)
        door5Record(app, .contains, "افتح الحساب من صفر؟", file: "OpenBooksView.swift", line: 247)
        door5Record(app, .button, "افتح من صفر", file: "OpenBooksView.swift", line: 248)
        // «إلغاء» في `confirmationDialog` (sheet) — البحث بـ`.any` زي بند ١٢٤.
        door5Record(app, .any, "إلغاء", file: "OpenBooksView.swift", line: 249)
        door5Shot(app, "افتح من صفر")
        door5Finish("افتح من صفر")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }

    func testTheDemoMonthDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard openBooks(app) else { return XCTFail("«بداية الحساب» مش في المزيد") }
        guard door5Tap(app, .button, "املا شهر تجريبي (بيانات وهمية)") else {
            return
        }
        guard door5Shown(app, .contains, "الشهر التجريبي بيتملى") else {
            return
        }
        door5Record(app, .any, "املا شهر تجريبي (بيانات وهمية)", file: "OpenBooksView.swift", line: 256)
        door5Record(app, .contains, "الشهر التجريبي بيتملى", file: "OpenBooksView.swift", line: 263)
        door5Record(app, .button, "املا شهر تجريبي", file: "OpenBooksView.swift", line: 265)
        door5Shot(app, "الشهر التجريبي")
        door5Finish("الشهر التجريبي")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
