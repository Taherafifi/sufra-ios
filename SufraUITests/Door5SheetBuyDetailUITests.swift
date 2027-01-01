import XCTest

/// باب ٥ — شيت تفاصيل المشترى (BuyDetailView.swift) من صف في تاب المشتريات، وسؤال حذفه.
/// التست بيقفل السؤال بـ«إلغاء» — مفيش مشترى بيتحذف.
final class Door5SheetBuyDetailUITests: XCTestCase {

    func testTheBuyDetailAndItsDeleteDialogRecordTheirItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المشتريات") else { return XCTFail("تاب «المشتريات» مش في التاب بار") }
        _ = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        guard door5Tap(app, .text, "صابون") else {
            return
        }
        guard door5Shown(app, .button, "احذف المشتريات دي") else {
            return
        }

        door5Record(app, .button, "احذف المشتريات دي", file: "BuyDetailView.swift", line: 29)
        door5Record(app, .text, "الفاتورة", file: "BuyDetailView.swift", line: 114)
        door5Record(app, .button, "تم", file: "BuyDetailView.swift", line: 55)

        app.buttons.matching(identifier: "احذف المشتريات دي").firstMatch.tap()
        door5Record(app, .contains, "تحذف المشتريات دي", file: "BuyDetailView.swift", line: 59)
        door5Record(app, .button, "احذف", file: "BuyDetailView.swift", line: 60)
        door5Shot(app, "تفاصيل المشترى")
        door5Finish("تفاصيل المشترى")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
        if app.buttons["تم"].exists { app.buttons["تم"].tap() }
    }
}
