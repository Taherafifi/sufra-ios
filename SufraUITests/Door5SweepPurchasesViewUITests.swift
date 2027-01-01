import XCTest

/// باب ٥ — مسح شاشة «المشتريات» (PurchasesView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM PurchasesView.swift:<سطر> PASS|FAIL.
final class Door5SweepPurchasesViewUITests: XCTestCase {

    func testThePurchasesViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المشتريات") else {
            return XCTFail("تاب «المشتريات» مش في التاب بار")
        }
        _ = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        door5Record(app, .text, "جنيه", file: "PurchasesView.swift", line: 434)
        door5Record(app, .text, "جنيه", file: "PurchasesView.swift", line: 663)
        door5Record(app, .textfield, "الوحدة", file: "PurchasesView.swift", line: 727)
        door5Record(app, .text, "الأصناف", file: "PurchasesView.swift", line: 848)
        door5Record(app, .textfield, "اشتريت خمسة كيلو طماطم بخمسين جنيه", file: "PurchasesView.swift", line: 850)
        door5Record(app, .text, "التصنيف", file: "PurchasesView.swift", line: 965)
        door5Record(app, .text, "اختار صور الفاتورة", file: "PurchasesView.swift", line: 986)
        door5Record(app, .text, "صوّر الفاتورة", file: "PurchasesView.swift", line: 992)
        door5Record(app, .button, "تم", file: "PurchasesView.swift", line: 1216)
        door5Shot(app, "المشتريات")
        door5Finish("المشتريات")
    }
}
