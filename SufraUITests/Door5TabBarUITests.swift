import XCTest

/// باب ٥: أسماء التابات الأربعة في شريط التابات (RootView.swift) — كانت «غير مغطى» في سجل الـ١١٨٥.
/// التست بيفتح التطبيق وبيقف — مفيش تنقّل ولا كتابة ولا أي تغيير.
final class Door5TabBarUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// RootView.swift:153 «الرئيسية» · :167 «المشتريات» · :190 «المخزون» · :208 «المزيد».
    func testTheTabBarCarriesItsFourNames() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 30), "شريط التابات مش على الشاشة")

        XCTAssertTrue(bar.buttons["الرئيسية"].waitForExistence(timeout: 20),
                      "تاب «الرئيسية» مش في شريط التابات (RootView.swift:153)")
        XCTAssertTrue(bar.buttons["المشتريات"].waitForExistence(timeout: 20),
                      "تاب «المشتريات» مش في شريط التابات (RootView.swift:167)")
        XCTAssertTrue(bar.buttons["المخزون"].waitForExistence(timeout: 20),
                      "تاب «المخزون» مش في شريط التابات (RootView.swift:190)")
        XCTAssertTrue(bar.buttons["المزيد"].waitForExistence(timeout: 20),
                      "تاب «المزيد» مش في شريط التابات (RootView.swift:208)")
    }
}
