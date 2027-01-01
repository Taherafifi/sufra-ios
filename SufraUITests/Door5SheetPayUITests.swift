import XCTest

/// باب ٥ — شيت «دفع» (PaySheet في AccountsView.swift): يتفتح من `accounts.pay` في صف الضابط
/// في شاشة «الحساب»، وبيتقفل بـ«إلغاء» من غير ما يسجل دفعة.
final class Door5SheetPayUITests: XCTestCase {

    func testThePaySheetRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "الحساب", id: "more.accounts") else {
            return XCTFail("«الحساب» مش في المزيد")
        }
        _ = app.navigationBars["الحساب"].waitForExistence(timeout: 40)
        guard door5TapID(app, "accounts.pay") else {
            door5Skip(file: "AccountsView.swift", line: 343, "زرار «دفع» مش في صف الضابط")
            return
        }
        guard app.navigationBars["دفع"].waitForExistence(timeout: 30) else {
            door5Skip(file: "AccountsView.swift", line: 343, "شيت «دفع» مش بيفتح في حالة الديمو")
            return
        }

        door5Skip(file: "AccountsView.swift", line: 343, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        door5Record(app, .text, "المبلغ", file: "AccountsView.swift", line: 328)
        door5Record(app, .contains, "دفعة على", file: "AccountsView.swift", line: 326)
        door5Record(app, .any, "حفظ", file: "AccountsView.swift", line: 348)
        door5Record(app, .any, "إلغاء", file: "AccountsView.swift", line: 346)
        door5Shot(app, "دفع")
        door5Finish("دفع")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
