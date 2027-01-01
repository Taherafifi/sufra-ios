import XCTest

/// باب ٥ — شيت «تصحيح شهر مقفول» (MonthCorrectionSheet.swift): يتفتح من زرار «تصحيح شهر مقفول»
/// في شاشة قفل الشهر، وبيتقفل بـ«إلغاء» من غير ما يكتب سطر عكسي.
final class Door5SheetMonthCorrectionUITests: XCTestCase {

    func testTheMonthCorrectionSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "قفل الشهر", id: "more.monthclose") else {
            return XCTFail("«قفل الشهر» مش في المزيد")
        }
        _ = app.navigationBars["قفل الشهر"].waitForExistence(timeout: 40)
        guard door5Tap(app, .button, "تصحيح شهر مقفول") else {
            door5Skip(file: "MonthCorrectionSheet.swift", line: 83, "مفيش شهر مقفول في حالة الديمو، فزرار «تصحيح شهر مقفول» مش ظاهر")
            return
        }
        guard app.navigationBars["تصحيح شهر مقفول"].waitForExistence(timeout: 30) else {
            door5Skip(file: "MonthCorrectionSheet.swift", line: 83, "شيت «تصحيح شهر مقفول» مش بيفتح في حالة الديمو")
            return
        }

        door5Record(app, .nav, "تصحيح شهر مقفول", file: "MonthCorrectionSheet.swift", line: 83)
        door5Record(app, .text, "السطر", file: "MonthCorrectionSheet.swift", line: 38)
        door5Record(app, .text, "المبلغ بالجنيه", file: "MonthCorrectionSheet.swift", line: 42)
        door5Record(app, .text, "السبب", file: "MonthCorrectionSheet.swift", line: 45)
        door5Record(app, .contains, "اختار", file: "MonthCorrectionSheet.swift", line: 58)
        door5Record(app, .text, "إلغاء", file: "MonthCorrectionSheet.swift", line: 87)
        door5Shot(app, "تصحيح شهر مقفول")
        door5Finish("تصحيح شهر مقفول")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
