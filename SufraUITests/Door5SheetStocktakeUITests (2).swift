import XCTest

/// باب ٥ — شاشة «جرد موجّه» (StocktakeView) وحوار «تأكيد الجرد» (:84) من تاب المخزون:
/// الترتيب: الشاشة تفتح → سجّل :95/:44/:116 → دوس «جرد» :124 → الـalert يفتح → سجّل :84/:89/:91 → لقطة.
/// «إلغاء» هنا جوّه `alert` (role .cancel) — بحث `.button` زي باقي الـalerts. مفيش جرد بيتثبت.
final class Door5SheetStocktakeUITests: XCTestCase {

    func testTheStocktakeDialogRecordsItsItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المخزون") else { return XCTFail("تاب «المخزون» مش في التاب بار") }
        _ = app.navigationBars["المخزون"].waitForExistence(timeout: 40)
        door5Record(app, .button, "جرد موجّه", file: "InventoryView.swift", line: 124)
        guard door5Tap(app, .button, "جرد موجّه") else {
            return XCTFail("زرار «جرد موجّه» مش في المخزون")
        }

        // الشاشة: نستنى عنوان الـnav «جرد موجّه» أو خانة العدّ نفسها — مش زرار «سجّل» (ده جوّه الـalert).
        let nav = app.navigationBars["جرد موجّه"]
        let countField = app.textFields["stocktake.count"]
        let screenReady = nav.waitForExistence(timeout: 30) || countField.waitForExistence(timeout: 10)
        if !screenReady {
            return XCTFail("شاشة «جرد موجّه» مافتحتش (لا عنوان nav ولا خانة العدّ)")
        }
        _ = countField.waitForExistence(timeout: 10)

        door5Record(app, .text, "جرد موجّه", file: "StocktakeView.swift", line: 95)
        // «اسم الصنف» placeholder خانة البحث في `FieldRow`، و«العدّ» placeholder خانة العدّ — النوع `.textfield`.
        door5Record(app, .textfield, "اسم الصنف", file: "StocktakeView.swift", line: 44)
        door5Record(app, .textfield, "العدّ", file: "StocktakeView.swift", line: 116)

        // «جرد» جوّه صف الـList (borderless) — دوسة على الزرار نفسه، وبعدها الـalert هو اللي يتحكم.
        door5Record(app, .button, "جرد", file: "StocktakeView.swift", line: 124)
        guard door5Tap(app, .button, "جرد") else {
            return XCTFail("زرار «جرد» مش في صف الجرد")
        }
        guard door5Shown(app, .contains, "تأكيد الجرد") else {
            return XCTFail("alert «تأكيد الجرد» مافتحش")
        }

        door5Record(app, .contains, "تأكيد الجرد", file: "StocktakeView.swift", line: 84)
        door5Record(app, .button, "سجّل", file: "StocktakeView.swift", line: 89)
        door5Record(app, .button, "إلغاء", file: "StocktakeView.swift", line: 91)
        door5Shot(app, "تأكيد الجرد")
        door5Finish("تأكيد الجرد")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
