import XCTest

/// باب ٥ — مسح شاشة «مصروف» (SpendView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM SpendView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepSpendViewUITests: XCTestCase {

    func testTheSpendViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "مصروف", id: "more.spend") else {
            return XCTFail("«مصروف» مش في المزيد")
        }
        _ = app.navigationBars["مصروف"].waitForExistence(timeout: 40)
        door5Record(app, .text, "المبلغ", file: "SpendView.swift", line: 73)
        door5Record(app, .text, "اختار", file: "SpendView.swift", line: 77)
        door5Record(app, .contains, "التاريخ", file: "SpendView.swift", line: 99)
        door5Record(app, .text, "مصروف", file: "SpendView.swift", line: 172)
        door5Shot(app, "مصروف")
        door5Finish("مصروف")
    }
}
