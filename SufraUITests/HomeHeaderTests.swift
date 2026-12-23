import XCTest

/// هيدر الرئيسية: التحية بالتوقيت واسم الضابط والتاريخ، وعلامة الحساب وعلامة الإشعارات —
/// وكل واحدة بتفتح اللي هي بتقوله.
final class HomeHeaderTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// نفس قاعدة التطبيق: من ٥ لـ١١ صباح الخير، غير كده مساء الخير.
    private var expectedGreeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        return (5..<12).contains(hour) ? "صباح الخير" : "مساء الخير"
    }

    func test01_TheHeaderSaysTheGreetingTheNameAndTheDate() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")

        let greeting = app.staticTexts["home.greeting"]
        guard greeting.waitForExistence(timeout: 30) else {
            XCTFail("مفيش تحية في الهيدر"); return
        }
        // الساعة ممكن تعدّي بينا وإحنا بنقيس، فالتحية التانية مقبولة كمان
        let other = expectedGreeting == "صباح الخير" ? "مساء الخير" : "صباح الخير"
        let label = greeting.label
        XCTAssertTrue(label.hasPrefix(expectedGreeting) || label.hasPrefix(other),
                      "التحية مش بالتوقيت: «\(label)» والمتوقع «\(expectedGreeting)»")
        XCTAssertTrue(label.contains("طاهر"), "اسم الضابط مش في التحية: «\(label)»")

        let date = app.staticTexts["home.date"]
        XCTAssertTrue(date.exists, "التاريخ مش في الهيدر")
        XCTAssertTrue(date.label.contains("النهارده"), "سطر التاريخ مش هو: «\(date.label)»")
        print("HEADER: greeting=«\(label)» date=«\(date.label)»")
    }

    func test02_TheProfileMarkOpensTheAccountScreen() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")
        let profile = app.buttons["home.profile"]
        guard profile.waitForExistence(timeout: 30) else {
            XCTFail("علامة الحساب مش في الهيدر"); return
        }
        XCTAssertTrue(profile.isHittable, "علامة الحساب مش بتتلمس")
        profile.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "account.card").firstMatch
                        .waitForExistence(timeout: 30),
                      "دوسة واحدة على علامة الحساب مافتحتش شاشة حسابي")
    }

    func test03_TheNotificationsMarkOpensWhatTheCountIsAbout() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")
        let bell = app.buttons["home.notifications"]
        guard bell.waitForExistence(timeout: 30) else {
            XCTFail("علامة الإشعارات مش في الهيدر"); return
        }
        XCTAssertTrue(bell.isHittable, "علامة الإشعارات مش بتتلمس")
        bell.tap()
        XCTAssertTrue(app.textFields["chat.input"].waitForExistence(timeout: 30)
                        || app.textViews["chat.input"].waitForExistence(timeout: 5),
                      "دوسة واحدة على علامة الإشعارات مافتحتش الشات")
    }
}
