import XCTest

/// باب ٥ — مسح شاشة «دفتر الخزنة» (CashBookView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM CashBookView.swift:<سطر> PASS|FAIL.
final class Door5SweepCashBookViewUITests: XCTestCase {

    func testTheCashBookViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "دفتر الخزنة", id: "more.cashbook") else {
            return XCTFail("«دفتر الخزنة» مش في المزيد")
        }
        _ = app.navigationBars["دفتر الخزنة"].waitForExistence(timeout: 40)
        door5Record(app, .text, "من غير تاريخ", file: "CashBookView.swift", line: 79)
        door5Record(app, .text, "دفتر الخزنة", file: "CashBookView.swift", line: 104)
        door5Shot(app, "دفتر الخزنة")
        door5Finish("دفتر الخزنة")
    }
}
