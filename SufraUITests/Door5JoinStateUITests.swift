import XCTest

/// باب ٥ — شاشة الانضمام لكتيبة (`RootGate.Screen.join`).
///
/// الشاشة دي بتفتح لحساب قُرأ له إنه مش في أي كتيبة. `AppModel.enterDemo` بياخد
/// `SUFRA_DEMO_ABSENT=1` وبينادي نفس `memberGone()` اللي المسار الحقيقي بيناديها، فالبوابة
/// بترجع `.join` — نفس البناء، حالة مختلفة.
///
/// البنود اللي بيتثبتها (أرقام السطور من `Sufra/JoinBattalionView.swift`):
/// :20 «حسابك مش مربوط بكتيبة» · :25 «الكود» · :37 «خروج من الحساب»
///
/// ملاحظة: `DeadSessionUITests` بيثبت نفس الجملة بتاعة :20 من غير ما يسجّلها بالبند، فالسطر
/// هنا مش تكرار لتغطية ناقصة — ده تسجيل البند نفسه بالطريقة اللي السجل بيقراها.
final class Door5JoinStateUITests: XCTestCase {

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_ABSENT"] = "1"
        app.launch()
        return app
    }

    func testTheJoinScreenRecordsItsTitleCodeFieldAndSignOut() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["حسابك مش مربوط بكتيبة"].waitForExistence(timeout: 120),
                      "شاشة الانضمام مافتحتش — `SUFRA_DEMO_ABSENT` مش واصل")
        XCTAssertFalse(app.staticTexts["الرئيسية"].exists,
                       "حساب مش في كتيبة شاف تاب الرئيسية")

        door5Record(app, .text, "حسابك مش مربوط بكتيبة", file: "JoinBattalionView.swift", line: 20)
        door5Record(app, .text, "الكود", file: "JoinBattalionView.swift", line: 25)
        door5Record(app, .button, "خروج من الحساب", file: "JoinBattalionView.swift", line: 37)
        door5Finish("الانضمام لكتيبة")
    }
}
