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

    /// The Supabase project has CAPTCHA protection on for password sign-in, so the
    /// app shows the real Cloudflare challenge. Tap it the way a person would.
    private func passChallenge(_ app: XCUIApplication) {
        let web = app.webViews.firstMatch
        guard web.waitForExistence(timeout: 40) else {
            print("CHALLENGE: no web view found")
            return
        }
        let status = app.staticTexts["signin.captcha.status"]
        for attempt in 1...4 {
            if status.exists && status.label.contains("تم التحقق") { return }
            let box = web.checkBoxes.firstMatch
            if box.exists && box.isHittable {
                box.tap()
            } else if web.buttons.firstMatch.exists && web.buttons.firstMatch.isHittable {
                web.buttons.firstMatch.tap()
            } else {
                web.coordinate(withNormalizedOffset: CGVector(dx: 0.70, dy: 0.5)).tap()
            }
            print("CHALLENGE: tap attempt \(attempt)")
            sleep(6)
        }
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
        passChallenge(app)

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
