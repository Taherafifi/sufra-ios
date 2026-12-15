import XCTest

final class SufraUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ name: String, _ shot: XCUIScreenshot) {
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testScreens() throws {
        let env = ProcessInfo.processInfo.environment
        let refreshToken = env["SUFRA_REFRESH_TOKEN"] ?? ""

        let app = XCUIApplication()
        if !refreshToken.isEmpty {
            app.launchEnvironment["SUFRA_REFRESH_TOKEN"] = refreshToken
        }
        app.launch()

        let total = app.staticTexts["inventory.total"]
        if !refreshToken.isEmpty && total.waitForExistence(timeout: 150) {
            attach("01-inventory", app.screenshot())
            print("SHOTS: inventory rendered")

            let dayTab = app.tabBars.buttons.element(boundBy: 1)
            if dayTab.waitForExistence(timeout: 20) {
                dayTab.tap()
                if app.staticTexts["day.net"].waitForExistence(timeout: 40) {
                    attach("02-day", app.screenshot())
                    print("SHOTS: day rendered")
                } else {
                    attach("02-day-missing", app.screenshot())
                    print("SHOTS: day screen did not render")
                }
                app.tabBars.buttons.element(boundBy: 0).tap()
                sleep(2)
            }

            app.buttons["inventory.signout"].tap()
            sleep(3)
            attach("02-signin", app.screenshot())
            XCTAssertTrue(app.textFields["signin.email"].waitForExistence(timeout: 40),
                          "sign-in screen did not render after signing out")
            print("SHOTS: sign-in rendered")
            return
        }

        // No session: the app starts on sign-in.
        let emailField = app.textFields["signin.email"]
        XCTAssertTrue(emailField.waitForExistence(timeout: 90), "sign-in screen did not render")
        attach("01-signin", app.screenshot())
        print("SHOTS: sign-in only (no session supplied)")
    }
}
