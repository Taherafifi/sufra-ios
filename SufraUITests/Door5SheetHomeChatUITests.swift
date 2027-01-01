import XCTest

/// باب ٥ — شيت «الشات» (ChatView.swift) من أيقونة الشات في الرئيسية: بيتفتح وبيتقفل بـ«تم»
/// من غير ما يبعت رسالة.
final class Door5SheetHomeChatUITests: XCTestCase {

    func testTheChatSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الرئيسية") else { return XCTFail("تاب «الرئيسية» مش في التاب بار") }
        guard door5TapID(app, "home.chat") else {
            door5Skip(file: "ChatView.swift", line: 226, "أيقونة الشات مش ظاهرة في الرئيسية")
            return
        }
        guard door5Shown(app, .nav, "الشات") else {
            door5Skip(file: "ChatView.swift", line: 226, "شيت الشات مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .nav, "الشات", file: "ChatView.swift", line: 226)
        door5Record(app, .button, "تم", file: "ChatView.swift", line: 229)
        door5Shot(app, "الشات")
        door5Finish("الشات")

        if app.buttons["تم"].exists { app.buttons["تم"].tap() }
    }
}
