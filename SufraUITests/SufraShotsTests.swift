import XCTest

/// Walks every screen in demo mode and attaches a real screenshot of it. No
/// account, no network: the app seeds its own sample battalion (DemoData).
/// The build exports these attachments as the PNGs that go to the user.
final class SufraShotsTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: \(name)")
    }

    private func app(demo: Bool, role: String = "owner") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        if demo {
            app.launchEnvironment["SUFRA_DEMO"] = "1"
            app.launchEnvironment["SUFRA_DEMO_ROLE"] = role
        }
        return app
    }

    private func waitFor(_ element: XCUIElement, _ seconds: TimeInterval = 60) -> Bool {
        element.waitForExistence(timeout: seconds)
    }

    /// The sign-in screen, with no demo data and no account.
    func test01_SignIn() throws {
        let app = app(demo: false)
        app.launch()
        XCTAssertTrue(waitFor(app.textFields["signin.email"]), "sign-in did not render")
        shot(app, "01-sign-in")
    }

    /// Every manager screen, in the order they sit on the tab bar.
    func test02_ManagerScreens() throws {
        let app = app(demo: true)
        app.launch()

        XCTAssertTrue(waitFor(app.staticTexts["inventory.total"]), "inventory did not render")
        shot(app, "02-inventory")

        let tabs = app.tabBars.buttons
        XCTAssertTrue(waitFor(tabs.element(boundBy: 1), 30), "tab bar missing")

        // اليومية: the day, then a counted figure so the closing block shows,
        // then the balance below it.
        tabs.element(boundBy: 1).tap()
        if waitFor(app.staticTexts["day.net"]) { shot(app, "03-today") }

        let countField = app.textFields["day.count"]
        if waitFor(countField, 20) {
            countField.tap()
            countField.typeText("6900")
            sleep(1)
            shot(app, "04-closing-with-shortfall")
        }
        for _ in 1...3 {
            app.swipeUp()
            sleep(1)
        }
        shot(app, "05-balance")

        // المشتريات: the list, then one receipt photo.
        tabs.element(boundBy: 2).tap()
        if waitFor(app.staticTexts["buy.total"]) {
            shot(app, "06-purchases")
            let thumb = app.images.element(boundBy: 0)
            if thumb.exists {
                thumb.tap()
                sleep(2)
                shot(app, "07-receipt-photo")
                if app.buttons["تم"].exists { app.buttons["تم"].tap() }
                sleep(1)
            }
            if app.buttons["buy.prices"].exists {
                app.buttons["buy.prices"].tap()
                sleep(2)
                shot(app, "08-price-history")
                if app.buttons["تم"].exists { app.buttons["تم"].tap() }
                sleep(1)
            }
        }

        // الوجبات
        tabs.element(boundBy: 3).tap()
        if waitFor(app.staticTexts["meal.cost"]) { shot(app, "09-meals") }

        // المزيد → المراقبة (a pushed screen), then back with the edge swipe
        tabs.element(boundBy: 4).tap()
        let monitorRow = app.staticTexts["المراقبة"]
        if waitFor(monitorRow, 30) {
            shot(app, "10-more")
            monitorRow.tap()
            if waitFor(app.navigationBars["المراقبة"], 30) { shot(app, "11-monitoring") }
            // the native back gesture: swipe in from the left edge
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: end)
            sleep(2)
            shot(app, "12-after-edge-swipe-back")

            let logRow = app.staticTexts["السجل"]
            if logRow.waitForExistence(timeout: 20) {
                logRow.tap()
                if waitFor(app.navigationBars["السجل"], 30) { shot(app, "13-log") }
            }
        }
    }

    /// The officer's own page, which is a different root for an officer account.
    func test03_OfficerPage() throws {
        let app = app(demo: true, role: "officer")
        app.launch()
        XCTAssertTrue(waitFor(app.staticTexts["officer.balance"]), "officer page did not render")
        shot(app, "14-officer-account")

        if app.buttons["كشفي"].exists {
            app.buttons["كشفي"].tap()
            sleep(1)
            shot(app, "15-officer-statement")
        }
        if app.buttons["سداد"].exists {
            app.buttons["سداد"].tap()
            sleep(1)
            shot(app, "16-officer-payments")
        }
    }
}
