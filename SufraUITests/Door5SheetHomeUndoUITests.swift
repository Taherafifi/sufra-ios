import XCTest

/// باب ٥ — سؤال «تراجع» في الرئيسية (HomeView.swift): بيتفتح من كارت التراجع، وبيتقفل بـ«إلغاء»
/// من غير ما يرجع المستند.
final class Door5SheetHomeUndoUITests: XCTestCase {

    func testTheHomeUndoDialogRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الرئيسية") else { return XCTFail("تاب «الرئيسية» مش في التاب بار") }
        guard door5Tap(app, .button, "تراجع") else {
            door5Skip(file: "HomeView.swift", line: 128, "مفيش عملية تترجع في حالة الديمو، فكارت «تراجع» مش ظاهر")
            return
        }

        door5Record(app, .button, "تراجع", file: "HomeView.swift", line: 129)
        // «إلغاء» في `confirmationDialog` (sheet) — البحث بـ`.any` زي بند ١٢٤.
        door5Record(app, .any, "إلغاء", file: "HomeView.swift", line: 130)
        door5Record(app, .contains, "هيرجع المستند لحالته", file: "HomeView.swift", line: 132)
        door5Shot(app, "تراجع")
        door5Finish("تراجع")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
