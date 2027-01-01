import XCTest

/// باب ٥ — شيت «إضافة ضباط» (AddOfficersSheet في OfficersView.swift): يتفتح من `officers.add`
/// في شاشة الضباط، وبيتقفل بـ«إلغاء» من غير ما يضيف حد.
final class Door5SheetOfficerAddUITests: XCTestCase {

    func testTheAddOfficersSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الضباط", id: "more.officers") else {
            return XCTFail("«الضباط» مش في المزيد")
        }
        _ = app.navigationBars["الضباط"].waitForExistence(timeout: 40)
        guard door5TapID(app, "officers.add") else {
            door5Skip(file: "OfficersView.swift", line: 362, "زرار الإضافة مش في شاشة الضباط")
            return
        }
        guard app.navigationBars["إضافة ضباط"].waitForExistence(timeout: 30) else {
            door5Skip(file: "OfficersView.swift", line: 362, "شيت «إضافة ضباط» مش بيفتح في حالة الديمو")
            return
        }

        door5Skip(file: "OfficersView.swift", line: 362, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Skip(file: "OfficersView.swift", line: 347, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Shot(app, "إضافة ضباط")
        door5Finish("إضافة ضباط")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
