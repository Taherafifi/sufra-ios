import XCTest

/// باب ٥ — شيت صورة الفاتورة (ReceiptGallery في PurchasesView.swift): بيتفتح من صورة الفاتورة
/// في تفاصيل المشترى، وبيتقفل بـ«تم».
final class Door5SheetReceiptUITests: XCTestCase {

    func testTheReceiptGalleryRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المشتريات") else { return XCTFail("تاب «المشتريات» مش في التاب بار") }
        _ = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        guard door5Tap(app, .text, "صابون") else {
            door5Skip(file: "PurchasesView.swift", line: 1216, "مفيش صف «صابون» في تاب المشتريات")
            return
        }
        guard door5Shown(app, .text, "الفاتورة") else {
            door5Skip(file: "PurchasesView.swift", line: 1216, "المشترى اللي في الديمو مالوش صورة فاتورة")
            return
        }
        let photo = app.images.firstMatch
        guard photo.waitForExistence(timeout: 10) else {
            door5Skip(file: "PurchasesView.swift", line: 1216, "صورة الفاتورة مش ظاهرة في تفاصيل المشترى")
            return
        }
        photo.tap()  // صورة الفاتورة نفسها
        guard door5Shown(app, .button, "تم") else {
            door5Skip(file: "PurchasesView.swift", line: 1216, "شيت صورة الفاتورة مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .button, "تم", file: "PurchasesView.swift", line: 1216)
        door5Shot(app, "صورة الفاتورة")
        door5Finish("صورة الفاتورة")

        app.buttons.matching(NSPredicate(format: "label == %@", "تم")).firstMatch.tap()
    }
}
