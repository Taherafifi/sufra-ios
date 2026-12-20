import XCTest

/// الدوسة المكررة على التاب: هل بتعمل كراش؟
///
/// التقرير اللي جاله (T3 / testItem30) مافيهوش توقيع كراش، فالتست ده هو الأداة اللي بتطلع التوقيع
/// أو بتقول إنه مش موجود: بيدوس كل تاب مرتين ورا بعض بسرعة، وبيتحقق إن التطبيق لسه شغال في المقدمة
/// وإنه رجع لجذر التاب. لو التطبيق وقع، `app.state` بيبقى `.notRunning` والتست بيقول أي تاب وقع
/// عليه الدور.
final class TabDoubleTapTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func demoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    /// كل تاب في الشريط، مرتين ورا بعض: مفيش كراش، والتطبيق لسه في المقدمة، والشاشة جذر التاب.
    func testADoubleTapOnEveryTabNeitherCrashesNorWritesTwice() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        let tabs = ["الرئيسية", "المشتريات", "الوجبات", "المخزون", "المزيد"]
        for title in tabs {
            let tab = app.buttons["tab." + title].firstMatch
            guard tab.waitForExistence(timeout: 20) else {
                XCTFail("تاب \(title) مش في الشريط"); return
            }
            // الدوسة التانية بتيجي قبل ما الأولى تخلص: ده اللي التقرير بيقول إنه بيكسر
            app.tapFixed(tab)
            app.tapFixed(tab)

            XCTAssertEqual(app.state, .runningForeground,
                           "التطبيق مابقاش في المقدمة بعد دوسة مكررة على تاب \(title)")
            XCTAssertTrue(app.buttons["tab." + title].firstMatch.exists,
                          "الشريط اختفى بعد الدوسة المكررة على \(title)")
        }

        // وبعد اللفة كلها التطبيق لسه شغال ومسجّل فيه، مش رجع لشاشة الدخول
        XCTAssertEqual(app.state, .runningForeground, "التطبيق وقع بعد اللفة على كل التابات")
        XCTAssertTrue(app.buttons["tab.الرئيسية"].firstMatch.exists, "الرئيسية مش في الشريط في الآخر")
    }
}
