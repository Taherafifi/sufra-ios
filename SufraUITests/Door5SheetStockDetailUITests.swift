import XCTest

/// باب ٥ — شيت تفاصيل الصنف (StockDetailView.swift): يتفتح بالدوس على صنف في تاب المخزون،
/// وبيتقفل بـ«تم».
final class Door5SheetStockDetailUITests: XCTestCase {

    func testTheStockDetailRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المخزون") else { return XCTFail("تاب «المخزون» مش في التاب بار") }
        _ = app.navigationBars["المخزون"].waitForExistence(timeout: 40)
        guard door5Tap(app, .text, "أرز") else {
            return
        }
        guard door5Shown(app, .text, "بالقطعة") else {
            return
        }

        door5Record(app, .text, "الرصيد", file: "StockDetailView.swift", line: 42)
        door5Record(app, .text, "قيمته", file: "StockDetailView.swift", line: 50)
        door5Record(app, .text, "بالقطعة", file: "StockDetailView.swift", line: 58)
        door5Record(app, .text, "الحركة", file: "StockDetailView.swift", line: 14)
        door5Shot(app, "تفاصيل الصنف")
        door5Finish("تفاصيل الصنف")

        if app.buttons["تم"].exists { app.buttons["تم"].tap() }
    }
}
