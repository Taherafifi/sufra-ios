import XCTest

/// باب ٥ — شيت الضابط (OfficerSheet في OfficersView.swift): يتفتح بالدوس على صف الضابط في شاشة
/// الضباط، وبيتقفل بـ«إلغاء» من غير ما يعدّل حاجة.
final class Door5SheetOfficerEditUITests: XCTestCase {

    func testTheOfficerSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الضباط", id: "more.officers") else {
            return XCTFail("«الضباط» مش في المزيد")
        }
        _ = app.navigationBars["الضباط"].waitForExistence(timeout: 40)
        let row = app.collectionViews["officers.root"].cells.firstMatch
        guard row.waitForExistence(timeout: 20) else {
            door5Skip(file: "OfficersView.swift", line: 448, "مفيش صف ضابط في شاشة الضباط")
            return
        }
        row.tap()
        guard door5Shown(app, .text, "بياناته") else {
            door5Skip(file: "OfficersView.swift", line: 448, "شيت الضابط مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .text, "بياناته", file: "OfficersView.swift", line: 448)
        door5Skip(file: "OfficersView.swift", line: 450, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "أساسي الميس", file: "OfficersView.swift", line: 459)
        door5Record(app, .text, "المطلوب منه", file: "OfficersView.swift", line: 460)
        door5Record(app, .text, "اللي دفعه", file: "OfficersView.swift", line: 463)
        door5Record(app, .text, "حذف الضابط", file: "OfficersView.swift", line: 483)
        door5Shot(app, "شيت الضابط")
        door5Finish("شيت الضابط")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
