import XCTest

/// باب ٥ — شيت صورة الفاتورة (ReceiptGallery في PurchasesView.swift): بيتفتح من صورة الفاتورة
/// في تفاصيل المشترى، وبيتقفل بـ«تم».
final class Door5SheetReceiptUITests: XCTestCase {

    func testTheReceiptGalleryRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المشتريات") else { return XCTFail("تاب «المشتريات» مش في التاب بار") }
        _ = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        guard door5Tap(app, .text, "صابون") else {
            return
        }
        guard door5Shown(app, .text, "الفاتورة") else {
            return
        }
        let photo = app.images.firstMatch
        guard photo.waitForExistence(timeout: 10) else {
            return
        }
        photo.tap()  // صورة الفاتورة نفسها
        guard door5Shown(app, .button, "تم") else {
            return
        }

        door5Record(app, .button, "تم", file: "PurchasesView.swift", line: 1216)
        door5Shot(app, "صورة الفاتورة")
        door5Finish("صورة الفاتورة")

        app.buttons.matching(NSPredicate(format: "label == %@", "تم")).firstMatch.tap()
    }
}
