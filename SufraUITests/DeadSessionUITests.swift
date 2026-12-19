import XCTest

/// الجلسة الميتة على الشاشة: a battalion was loaded, then the account turned out to be in none.
///
/// The complaint that started this: the deletion landed, the reply was lost, and the app kept the
/// officer on the manager's screens with the battalion's figures under a «مفيش اتصال» banner. The
/// join screen is where he lands now, and it must carry nothing of the battalion he lost.
final class DeadSessionUITests: XCTestCase {

    private func launch(absent: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        if absent { app.launchEnvironment["SUFRA_DEMO_ABSENT"] = "1" }
        app.launch()
        return app
    }

    /// ١) الحساب مش في كتيبة، والكتيبة كانت متحمّلة قبل كده: شاشة الانضمام، ومفيش ولا تاب ولا اسم
    /// كتيبة ولا رقم من أرقامها.
    func testAMemberThatIsGoneLandsOnTheJoinScreenWithNoneOfTheBattalion() {
        let app = launch(absent: true)
        XCTAssertTrue(app.staticTexts["حسابك مش مربوط بكتيبة"].waitForExistence(timeout: 25),
                      "شاشة الانضمام مش ظاهرة")
        XCTAssertFalse(app.tabBars.firstMatch.exists, "فيه تابات كتيبة على شاشة الانضمام")
        XCTAssertFalse(app.staticTexts["الرئيسية"].exists, "تاب الرئيسية ظاهر لحساب مش في كتيبة")
        XCTAssertFalse(app.staticTexts["الكتيبة ١"].exists, "اسم الكتيبة القديمة لسه على الشاشة")
    }

    /// ٢) الشاهد: نفس البناء من غير الحالة دي بيروح لشاشات الكتيبة، فالتغيير هو اللي عمل الفرق
    /// ومش حاجة تانية في البناء.
    func testTheSameBuildWithoutThatStateStaysOnTheBattalionScreens() {
        let app = launch(absent: false)
        XCTAssertTrue(app.staticTexts["الرئيسية"].waitForExistence(timeout: 25),
                      "المالك النشط ما وصلش لشاشاته")
        XCTAssertFalse(app.staticTexts["حسابك مش مربوط بكتيبة"].exists)
    }
}
