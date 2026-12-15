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
        XCTAssertTrue(emailField.waitForExistence(timeout: 60), "sign-in screen did not render")
        attach("01-signin", app.screenshot())

        let env = ProcessInfo.processInfo.environment
        guard let email = env["SUFRA_TEST_EMAIL"], !email.isEmpty,
              let password = env["SUFRA_TEST_PASSWORD"], !password.isEmpty
        else {
            print("UITEST: no credentials in environment, sign-in screen only")
            return
        }

        emailField.tap()
        emailField.typeText(email)

        let passwordField = app.secureTextFields["signin.password"]
        XCTAssertTrue(passwordField.waitForExistence(timeout: 20))
        passwordField.tap()
        passwordField.typeText(password)

        // Give the Turnstile widget time to hand back a token before submitting.
        sleep(8)
        attach("02-signin-filled", app.screenshot())

        app.buttons["signin.submit"].tap()

        let total = app.staticTexts["inventory.total"]
        let appeared = total.waitForExistence(timeout: 120)
        attach("03-after-signin", app.screenshot())
        if !appeared {
            print("UITEST: inventory did not appear")
            print(app.debugDescription)
        }
        XCTAssertTrue(appeared, "inventory screen did not appear after sign-in")
    }
}
