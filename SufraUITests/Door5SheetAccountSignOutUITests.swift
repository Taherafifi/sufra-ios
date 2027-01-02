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
        guard door5Tap(app, .button, "خروج") else {
            return
        }

        door5Record(app, .contains, "تخرج من الحساب", file: "AccountView.swift", line: 188)
        door5Record(app, .button, "خروج", file: "AccountView.swift", line: 189)
        // «إلغاء» في `confirmationDialog` (sheet) — البحث بـ`.any` زي بند ١٢٤.
        door5Record(app, .any, "إلغاء", file: "AccountView.swift", line: 190)
        door5Record(app, .contains, "هتحتاج تسجل دخول تاني", file: "AccountView.swift", line: 192)
        door5Shot(app, "خروج")
        door5Finish("خروج")

        if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
    }
}
