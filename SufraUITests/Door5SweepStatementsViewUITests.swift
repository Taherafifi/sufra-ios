import XCTest

/// باب ٥ — مسح شاشة «إرسال الكشوف» (StatementsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM StatementsView.swift:<سطر> PASS|FAIL.
final class Door5SweepStatementsViewUITests: XCTestCase {

    func testTheStatementsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "إرسال الكشوف", id: "more.statements") else {
            return XCTFail("«إرسال الكشوف» مش في المزيد")
        }
        _ = app.navigationBars["إرسال الكشوف"].waitForExistence(timeout: 40)
        door5Record(app, .text, "الضباط", file: "StatementsView.swift", line: 109)
        door5Record(app, .text, "إرسال الكشوف", file: "StatementsView.swift", line: 135)
        door5Record(app, .text, "اتسجل", file: "StatementsView.swift", line: 244)
        door5Record(app, .button, "تم", file: "StatementsView.swift", line: 263)
        door5Shot(app, "إرسال الكشوف")
        door5Finish("إرسال الكشوف")
    }
}
