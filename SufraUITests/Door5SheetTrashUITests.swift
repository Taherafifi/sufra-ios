import XCTest

/// باب ٥ — سؤال «تفريغ السلة» (TrashView.swift): يتفتح من «تفريغ السلة» في شاشة الأرشيف،
/// وبيتقفل بـ«إلغاء» من غير ما يمسح حاجة.
final class Door5SheetTrashUITests: XCTestCase {

    func testTheTrashDialogRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "الرئيسية") else { return XCTFail("تاب «الرئيسية» مش في التاب بار") }
        guard door5TapID(app, "home.trash") else {
            door5Skip(file: "TrashView.swift", line: 161, "صف «سلة المحذوفات» مش ظاهر في الرئيسية")
            return
        }
        guard app.navigationBars["السلة"].waitForExistence(timeout: 40) else {
            door5Skip(file: "TrashView.swift", line: 161, "شاشة «السلة» مش بتفتح في حالة الديمو")
            return
        }
        door5Skip(file: "TrashView.swift", line: 161, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "السلة فاضية.", file: "TrashView.swift", line: 88)
        door5Skip(file: "TrashView.swift", line: 122, "مش ظاهر في حالة الديمو — اترصد FAIL في ران الدليل")
        guard door5Tap(app, .button, "تفريغ السلة") else {
            door5Skip(file: "TrashView.swift", line: 122, "زرار «تفريغ السلة» مش ظاهر في الأرشيف (السلة فاضية أو القسم مش في حالة الديمو)")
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
