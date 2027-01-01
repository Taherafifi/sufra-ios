import XCTest

/// باب ٥ — سؤال «تفريغ السلة» (TrashView.swift): يتفتح من «تفريغ السلة» في شاشة الأرشيف،
/// وبيتقفل بـ«إلغاء» من غير ما يمسح حاجة.
final class Door5SheetTrashUITests: XCTestCase {

    func testTheTrashDialogRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الرئيسية") else { return XCTFail("تاب «الرئيسية» مش في التاب بار") }
        guard door5TapID(app, "home.trash") else {
            return
        }
        guard app.navigationBars["السلة"].waitForExistence(timeout: 40) else {
            return
        }
        door5Record(app, .text, "السلة فاضية.", file: "TrashView.swift", line: 88)
        guard door5Tap(app, .button, "تفريغ السلة") else {
            return
        }

        door5Record(app, .text, "فرّغها", file: "TrashView.swift", line: 130)
        door5Record(app, .contains, "ده بيمسح كل حاجة", file: "TrashView.swift", line: 128)
        door5Record(app, .text, "إلغاء", file: "TrashView.swift", line: 131)
        door5Shot(app, "تفريغ السلة")
        door5Finish("تفريغ السلة")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
