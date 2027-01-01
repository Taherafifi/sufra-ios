import XCTest

/// باب ٥ — مسح شاشة «قفل الشهر» (MonthCloseView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM MonthCloseView.swift:<سطر> PASS|FAIL — والـref في السجل هو سطر البند.
final class Door5SweepMonthCloseViewUITests: XCTestCase {

    func testTheMonthCloseViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "قفل الشهر", id: "more.monthclose") else {
            return XCTFail("«قفل الشهر» مش في المزيد")
        }
        _ = app.navigationBars["قفل الشهر"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الحالة", file: "MonthCloseView.swift", line: 173)
        door5Shot(app, "قفل الشهر")
        door5Finish("قفل الشهر")
    }
}
