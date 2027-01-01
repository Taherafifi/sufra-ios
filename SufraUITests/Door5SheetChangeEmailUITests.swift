import XCTest

/// باب ٥ — شاشة «تغيير الإيميل» (ChangeEmailView في AccountView.swift): بتتفتح من «حسابي»،
/// والتست بيسجل اللي بيبان قبل كلمة السر وبس — مفيش إيميل بيتغير.
final class Door5SheetChangeEmailUITests: XCTestCase {

    func testTheChangeEmailScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "حسابي", id: "more.account") else {
            return XCTFail("«حسابي» مش في المزيد")
        }
        _ = app.navigationBars["حسابي"].waitForExistence(timeout: 40)
        guard door5Tap(app, .button, "تغيير الإيميل") else {
            door5Skip(file: "AccountView.swift", line: 274, "زرار «تغيير الإيميل» مش ظاهر في حسابي")
            return
        }
        guard door5Shown(app, .nav, "تغيير الإيميل") else {
            door5Skip(file: "AccountView.swift", line: 274, "شاشة «تغيير الإيميل» مش بتفتح في حالة الديمو")
            return
        }
        door5Record(app, .nav, "تغيير الإيميل", file: "AccountView.swift", line: 274)
        door5Record(app, .any, "كلمة السر الحالية", file: "AccountView.swift", line: 227)
        door5Shot(app, "تغيير الإيميل")
        door5Finish("تغيير الإيميل")
        app.navigationBars.buttons.firstMatch.tap()
    }
}
