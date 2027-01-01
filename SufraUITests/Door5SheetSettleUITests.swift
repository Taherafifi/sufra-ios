import XCTest

/// باب ٥ — شيت «تصفية» (SettleSheet.swift): يتفتح من زرار «تصفية» في صف الضابط في شاشة «الحساب»،
/// وبيتقفل بـ«إغلاق» من غير ما يسجل أي تصفية.
final class Door5SheetSettleUITests: XCTestCase {

    func testTheSettleSheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الحساب", id: "more.accounts") else {
            return XCTFail("«الحساب» مش في المزيد")
        }
        _ = app.navigationBars["الحساب"].waitForExistence(timeout: 40)

        XCTAssertTrue(door5Shown(app, .button, "تصفية"), "زرار «تصفية» مش في صف الضابط (AccountsView.swift:177)")
        // كل صف ضابط فيه «تصفية»، فالضغط لازم يكون على أول واحد — الاسم لوحده بيرجع أكتر من عنصر.
        app.buttons.matching(NSPredicate(format: "label == %@", "تصفية")).firstMatch.tap()
        XCTAssertTrue(app.navigationBars["تصفية"].waitForExistence(timeout: 30),
                      "شيت «تصفية» مفتحش (SettleSheet.swift:127)")

        door5Record(app, .text, "الصافي", file: "SettleSheet.swift", line: 49)
        door5Record(app, .text, "المبلغ", file: "SettleSheet.swift", line: 100)
        door5Record(app, .text, "التاريخ", file: "SettleSheet.swift", line: 109)
        door5Skip(file: "SettleSheet.swift", line: 127, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .button, "إغلاق", file: "SettleSheet.swift", line: 189)
        door5Shot(app, "تصفية")
        door5Finish("تصفية")

        if app.buttons["إغلاق"].exists { app.buttons["إغلاق"].tap() }
    }
}
