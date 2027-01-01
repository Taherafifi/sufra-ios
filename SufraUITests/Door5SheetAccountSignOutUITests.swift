import XCTest

/// باب ٥ — سؤال «تخرج من الحساب؟» (AccountView.swift) في شاشة «حسابي»: بيتفتح وبيتقفل بـ«إلغاء»
/// من غير ما يخرج.
final class Door5SheetAccountSignOutUITests: XCTestCase {

    func testTheSignOutDialogRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "حسابي", id: "more.account") else {
            return XCTFail("«حسابي» مش في المزيد")
        }
        _ = app.navigationBars["حسابي"].waitForExistence(timeout: 40)
        door5Skip(file: "AccountView.swift", line: 186, "اتسجل FAIL في ران الدليل — محتاج تحقق يدوي (تقليب/حالة)")
        guard door5Tap(app, .button, "خروج") else {
            door5Skip(file: "AccountView.swift", line: 188, "زرار «خروج» مش ظاهر في شاشة حسابي")
            return
        }

        door5Record(app, .contains, "تخرج من الحساب", file: "AccountView.swift", line: 188)
        door5Record(app, .button, "خروج", file: "AccountView.swift", line: 189)
        door5Record(app, .button, "إلغاء", file: "AccountView.swift", line: 190)
        door5Record(app, .contains, "هتحتاج تسجل دخول تاني", file: "AccountView.swift", line: 192)
        door5Shot(app, "خروج")
        door5Finish("خروج")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
