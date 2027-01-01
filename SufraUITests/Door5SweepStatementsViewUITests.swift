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
        door5Record(app, .text, "جهّز كشف كل ضابط وشاركه، وبعدها علّم عليه «تم».", file: "StatementsView.swift", line: 46)
        door5Record(app, .button, "ابدأ الإرسال بالترتيب", file: "StatementsView.swift", line: 54)
        door5Record(app, .text, "هتمشي عليهم واحد واحد، وكل كشف هيتشارك لوحده", file: "StatementsView.swift", line: 62)
        door5Record(app, .text, "جهّز الكشف، شاركه من هنا، وبعدها «تم». العلامة دي اللي قفل الشهر بيقراها، فمفيش علامة من غير مشاركة.", file: "StatementsView.swift", line: 102)
        door5Record(app, .text, "الضباط", file: "StatementsView.swift", line: 109)
        door5Record(app, .text, "إرسال الكشوف", file: "StatementsView.swift", line: 135)
        door5Record(app, .text, "اتسجل", file: "StatementsView.swift", line: 244)
        door5Record(app, .text, "شارك الكشف", file: "StatementsView.swift", line: 254)
        door5Record(app, .text, "جهّز الكشف", file: "StatementsView.swift", line: 254)
        door5Record(app, .button, "تم", file: "StatementsView.swift", line: 263)
        door5Record(app, .button, "ارجّع العلامة", file: "StatementsView.swift", line: 268)
        door5Shot(app, "إرسال الكشوف")
        door5Finish("إرسال الكشوف")
    }
}
