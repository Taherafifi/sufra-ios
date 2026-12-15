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

    func testSignInScreenAndInventory() throws {
        let app = XCUIApplication()
        app.launch()

        let emailField = app.textFields["signin.email"]
        XCTAssertTrue(emailField.waitForExistence(timeout: 90), "sign-in screen did not render")
        attach("01-signin", app.screenshot())

        // Let the Turnstile widget load and settle.
        sleep(14)
        attach("02-signin-captcha", app.screenshot())

        let env = ProcessInfo.processInfo.environment
        let hasCreds = !(env["SUFRA_TEST_EMAIL"] ?? "").isEmpty
            && !(env["SUFRA_TEST_PASSWORD"] ?? "").isEmpty

        // With no credentials the test still exercises the real sign-in call with a
        // known-bad account: if Supabase answers "invalid credentials" rather than
        // "captcha failed", the captcha token was accepted and the pipeline works.
        let email = hasCreds ? env["SUFRA_TEST_EMAIL"]! : "probe-not-a-user@example.invalid"
        let password = hasCreds ? env["SUFRA_TEST_PASSWORD"]! : "wrong-password-probe"

        emailField.tap()
        emailField.typeText(email)

        let passwordField = app.secureTextFields["signin.password"]
        XCTAssertTrue(passwordField.waitForExistence(timeout: 20))
        passwordField.tap()
        passwordField.typeText(password)

        attach("03-signin-filled", app.screenshot())
        app.buttons["signin.submit"].tap()

        if hasCreds {
            let total = app.staticTexts["inventory.total"]
            let appeared = total.waitForExistence(timeout: 150)
            attach("04-inventory", app.screenshot())
            if !appeared {
                print("UITEST: inventory did not appear")
                print(app.debugDescription)
            }
            XCTAssertTrue(appeared, "inventory screen did not appear after sign-in")
        } else {
            let err = app.staticTexts["signin.error"]
            _ = err.waitForExistence(timeout: 90)
            attach("04-probe-result", app.screenshot())
            print("PROBE_RESULT: " + (err.exists ? err.label : "no error label"))
            print("PROBE_STATUS: " + (app.staticTexts["signin.captcha.debug"].exists
                                      ? app.staticTexts["signin.captcha.debug"].label : "no status"))
        }
    }
}
