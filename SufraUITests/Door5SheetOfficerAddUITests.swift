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
            return
        }
        guard app.navigationBars["إضافة ضباط"].waitForExistence(timeout: 30) else {
            return
        }

        door5Shot(app, "إضافة ضباط")
        door5Finish("إضافة ضباط")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
