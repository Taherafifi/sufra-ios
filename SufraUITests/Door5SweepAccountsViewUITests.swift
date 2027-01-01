import XCTest

/// باب ٥ — مسح شاشة «الحساب» (AccountsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM AccountsView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepAccountsViewUITests: XCTestCase {

    func testTheAccountsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الحساب", id: "more.accounts") else {
            return XCTFail("«الحساب» مش في المزيد")
        }
        _ = app.navigationBars["الحساب"].waitForExistence(timeout: 40)
        door5Record(app, .contains, "العرض", file: "AccountsView.swift", line: 48)
        door5Record(app, .text, "جدول", file: "AccountsView.swift", line: 50)
        door5Record(app, .text, "الحساب", file: "AccountsView.swift", line: 71)
        door5Record(app, .button, "كشف", file: "AccountsView.swift", line: 169)
        door5Record(app, .button, "دفع", file: "AccountsView.swift", line: 173)
        door5Record(app, .button, "تصفية", file: "AccountsView.swift", line: 177)
        door5Record(app, .text, "الضابط", file: "AccountsView.swift", line: 220)
        door5Record(app, .text, "مدفوع", file: "AccountsView.swift", line: 225)
        door5Record(app, .text, "الصافي", file: "AccountsView.swift", line: 226)
        door5Record(app, .text, "حذف", file: "AccountsView.swift", line: 294)
        door5Record(app, .text, "المبلغ", file: "AccountsView.swift", line: 328)
        door5Record(app, .text, "دفع", file: "AccountsView.swift", line: 343)
        door5Record(app, .button, "إلغاء", file: "AccountsView.swift", line: 346)
        door5Record(app, .text, "حفظ", file: "AccountsView.swift", line: 348)
        door5Record(app, .button, "تم", file: "AccountsView.swift", line: 445)
        door5Shot(app, "الحساب")
        door5Finish("الحساب")
    }
}
