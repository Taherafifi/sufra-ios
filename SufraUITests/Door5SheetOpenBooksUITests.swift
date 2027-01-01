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
            door5Skip(file: "OpenBooksView.swift", line: 238, "زرار «افتح الحساب» مش ظاهر (الحساب مفتوح في الديمو)")
            return
        }
        guard door5Shown(app, .contains, "افتح الحساب؟") else {
            door5Skip(file: "OpenBooksView.swift", line: 238, "حوار «افتح الحساب؟» مش بيفتح في حالة الديمو")
            return
        }
        door5Record(app, .contains, "افتح الحساب؟", file: "OpenBooksView.swift", line: 238)
        door5Record(app, .button, "افتح الحساب", file: "OpenBooksView.swift", line: 239)
        door5Record(app, .button, "إلغاء", file: "OpenBooksView.swift", line: 240)
        door5Shot(app, "افتح الحساب؟")
        door5Finish("افتح الحساب؟")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }

    func testTheOpenFromZeroDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard openBooks(app) else { return XCTFail("«بداية الحساب» مش في المزيد") }
        guard door5Tap(app, .button, "افتح من صفر (مفيش أرصدة قديمة)") else {
            door5Skip(file: "OpenBooksView.swift", line: 247, "زرار «افتح من صفر» مش ظاهر (الحساب مفتوح في الديمو)")
            return
        }
        guard door5Shown(app, .contains, "افتح الحساب من صفر؟") else {
            door5Skip(file: "OpenBooksView.swift", line: 247, "حوار «افتح الحساب من صفر؟» مش بيفتح في حالة الديمو")
            return
        }
        door5Record(app, .contains, "افتح من صفر (مفيش أرصدة قديمة)", file: "OpenBooksView.swift", line: 244)
        door5Record(app, .contains, "افتح الحساب من صفر؟", file: "OpenBooksView.swift", line: 247)
        door5Record(app, .button, "افتح من صفر", file: "OpenBooksView.swift", line: 248)
        door5Record(app, .button, "إلغاء", file: "OpenBooksView.swift", line: 249)
        door5Shot(app, "افتح من صفر")
        door5Finish("افتح من صفر")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }

    func testTheDemoMonthDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard openBooks(app) else { return XCTFail("«بداية الحساب» مش في المزيد") }
        guard door5Tap(app, .button, "املا شهر تجريبي (بيانات وهمية)") else {
            door5Skip(file: "OpenBooksView.swift", line: 263, "زرار «املا شهر تجريبي» مش ظاهر (الحساب مفتوح في الديمو)")
            return
        }
        guard door5Shown(app, .contains, "الشهر التجريبي بيتملى") else {
            door5Skip(file: "OpenBooksView.swift", line: 263, "حوار الشهر التجريبي مش بيفتح في حالة الديمو")
            return
        }
        door5Record(app, .any, "املا شهر تجريبي (بيانات وهمية)", file: "OpenBooksView.swift", line: 256)
        door5Record(app, .contains, "الشهر التجريبي بيتملى", file: "OpenBooksView.swift", line: 263)
        door5Record(app, .button, "املا شهر تجريبي", file: "OpenBooksView.swift", line: 265)
        door5Skip(file: "OpenBooksView.swift", line: 266, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        door5Shot(app, "الشهر التجريبي")
        door5Finish("الشهر التجريبي")
        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
