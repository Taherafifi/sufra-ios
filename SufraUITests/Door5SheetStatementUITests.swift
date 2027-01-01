import XCTest

/// باب ٥ — شيت «كشف» (StatementSheet في AccountsView.swift): يتفتح من `accounts.statement` في صف
/// الضابط، وبيتقفل بـ«تم» من غير ما يصدّر ملف.
final class Door5SheetStatementUITests: XCTestCase {

    func testTheStatementSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الحساب", id: "more.accounts") else {
            return XCTFail("«الحساب» مش في المزيد")
        }
        _ = app.navigationBars["الحساب"].waitForExistence(timeout: 40)
        guard door5TapID(app, "accounts.statement") else {
            door5Skip(file: "AccountsView.swift", line: 449, "زرار «كشف» مش في صف الضابط")
            return
        }
        guard door5Shown(app, .text, "مشاركة الكشف PDF") else {
            door5Skip(file: "AccountsView.swift", line: 449, "شيت «كشف» مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .contains, "كشف", file: "AccountsView.swift", line: 449)
        door5Record(app, .text, "وجباته", file: "AccountsView.swift", line: 415)
        door5Record(app, .text, "مشاركة الكشف PDF", file: "AccountsView.swift", line: 437)
        door5Record(app, .text, "تم", file: "AccountsView.swift", line: 453)
        door5Shot(app, "كشف")
        door5Finish("كشف")

        if app.buttons["تم"].exists { app.buttons["تم"].tap() }
    }
}
