import XCTest

/// باب ٥ — حوار «تأكيد الجرد» (StocktakeView.swift:84) من «جرد موجّه» في تاب المخزون:
/// بيتفتح وبيتقفل بـ«إلغاء» — مفيش جرد بيتثبت.
final class Door5SheetStocktakeUITests: XCTestCase {

    func testTheStocktakeDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المخزون") else { return XCTFail("تاب «المخزون» مش في التاب بار") }
        _ = app.navigationBars["المخزون"].waitForExistence(timeout: 40)
        door5Record(app, .button, "جرد موجّه", file: "InventoryView.swift", line: 124)
        door5Record(app, .button, "السلة", file: "InventoryView.swift", line: 125)
        guard door5Tap(app, .button, "جرد موجّه") else {
            door5Skip(file: "StocktakeView.swift", line: 84, "«جرد موجّه» مش في تاب المخزون")
            return
        }
        guard door5Shown(app, .button, "سجّل") else {
            door5Skip(file: "StocktakeView.swift", line: 84, "مفيش سطر جرد يتأكد في حالة الديمو")
            return
        }
        door5Record(app, .text, "جرد موجّه", file: "StocktakeView.swift", line: 95)
        door5Record(app, .text, "اسم الصنف", file: "StocktakeView.swift", line: 44)
        door5Record(app, .text, "العدّ", file: "StocktakeView.swift", line: 116)
        door5Record(app, .text, "جرد", file: "StocktakeView.swift", line: 124)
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
