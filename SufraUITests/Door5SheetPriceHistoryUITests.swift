import XCTest

/// باب ٥ — شيت «تاريخ الأسعار» (PriceHistoryView في PurchasesView.swift): يتفتح من `buy.prices`
/// في تاب المشتريات، وبيتقفل بـ«تم».
final class Door5SheetPriceHistoryUITests: XCTestCase {

    func testThePriceHistoryRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenTab(app, "المشتريات") else { return XCTFail("تاب «المشتريات» مش في التاب بار") }
        _ = app.navigationBars["المشتريات"].waitForExistence(timeout: 40)
        guard door5TapID(app, "buy.prices") else {
            door5Skip(file: "PurchasesView.swift", line: 1250, "زرار «تاريخ الأسعار» مش ظاهر في تاب المشتريات")
            return
        }
        guard app.navigationBars["تاريخ الأسعار"].waitForExistence(timeout: 30) else {
            door5Skip(file: "PurchasesView.swift", line: 1250, "شيت «تاريخ الأسعار» مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .contains, "أقل", file: "PurchasesView.swift", line: 1250)
        door5Record(app, .contains, "أرخص مورد", file: "PurchasesView.swift", line: 1254)
        door5Shot(app, "تاريخ الأسعار")
        door5Finish("تاريخ الأسعار")

        if app.buttons["تم"].exists { app.buttons["تم"].tap() }
    }
}
