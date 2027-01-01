import XCTest

/// باب ٥ — حوار «تأكيد الجرد» (StocktakeView.swift:84) من «جرد موجّه» في تاب المخزون:
/// بيتفتح وبيتقفل بـ«إلغاء» — مفيش جرد بيتثبت.
final class Door5SheetStocktakeUITests: XCTestCase {

    func testTheStocktakeDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المخزون") else { return XCTFail("تاب «المخزون» مش في التاب بار") }
        _ = app.navigationBars["المخزون"].waitForExistence(timeout: 40)
        guard door5Tap(app, .button, "جرد موجّه") else {
            door5Skip(file: "StocktakeView.swift", line: 84, "«جرد موجّه» مش في تاب المخزون")
            return
        }
        guard door5Shown(app, .button, "سجّل") else {
            door5Skip(file: "StocktakeView.swift", line: 84, "مفيش سطر جرد يتأكد في حالة الديمو")
            return
        }
        app.buttons.matching(identifier: "سجّل").firstMatch.tap()
        guard door5Shown(app, .contains, "تأكيد الجرد") else {
            door5Skip(file: "StocktakeView.swift", line: 84, "حوار «تأكيد الجرد» مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .contains, "تأكيد الجرد", file: "StocktakeView.swift", line: 84)
        door5Record(app, .button, "سجّل", file: "StocktakeView.swift", line: 89)
        door5Record(app, .button, "إلغاء", file: "StocktakeView.swift", line: 91)
        door5Shot(app, "تأكيد الجرد")
        door5Finish("تأكيد الجرد")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
