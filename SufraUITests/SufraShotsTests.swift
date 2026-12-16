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

    /// Scrolls until the element can actually be tapped, so a screenshot never
    /// depends on where a row happens to fall.
    @discardableResult
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 8) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
            sleep(1)
        }
        return element.exists && element.isHittable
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

        XCTAssertTrue(waitFor(app.staticTexts["home.cash"]), "الرئيسية did not render")
        shot(app, "02-home")

        let tabs = app.tabBars.buttons
        XCTAssertTrue(waitFor(tabs.element(boundBy: 1), 30), "tab bar missing")

        // اليومية: the day, then the closing block with a counted figure typed in,
        // then the balance under it.
        tabs.element(boundBy: 1).tap()
        if waitFor(app.staticTexts["day.net"]) { shot(app, "03-today") }

        let countField = app.textFields["day.count"]
        if reveal(countField, in: app) {
            countField.tap()
            countField.typeText("6900")
            sleep(1)
            // scrolling dismisses the keyboard, so the block is fully visible
            app.swipeUp()
            sleep(1)
            shot(app, "04-closing-with-shortfall")
        } else {
            print("SHOT-MISS: day.count never became tappable")
            shot(app, "04-closing-with-shortfall-missing")
        }

        // الميزان sits below the closing block
        for _ in 1...2 { app.swipeUp(); sleep(1) }
        shot(app, "05-balance")

        // المشتريات: the list, one receipt photo, and the price history sheet.
        tabs.element(boundBy: 2).tap()
        if waitFor(app.staticTexts["buy.total"]) {
            shot(app, "06-purchases")
            let thumb = app.images.element(boundBy: 0)
            if thumb.exists && thumb.isHittable {
                thumb.tap()
                sleep(2)
                shot(app, "07-receipt-photo")
                if app.buttons["تم"].exists { app.buttons["تم"].tap() }
                sleep(1)
            }
            let prices = app.navigationBars.buttons["buy.prices"]
            if prices.waitForExistence(timeout: 15) {
                prices.tap()
                sleep(2)
                shot(app, "08-price-history")
                if app.buttons["تم"].exists { app.buttons["تم"].tap() }
                sleep(1)
            } else {
                print("SHOT-MISS: buy.prices not found in the navigation bar")
            }
        }

        // الوجبات
        tabs.element(boundBy: 3).tap()
        if waitFor(app.staticTexts["meal.cost"]) { shot(app, "09-meals") }

        // المزيد → المراقبة (a pushed screen), then back with the edge swipe
        tabs.element(boundBy: 4).tap()
        let monitorRow = app.staticTexts["المراقبة"]
        guard waitFor(monitorRow, 30) else {
            print("SHOT-MISS: المزيد never rendered")
            return
        }
        shot(app, "10-more")

        let inventoryRow = app.staticTexts["المخزون"]
        if inventoryRow.waitForExistence(timeout: 20) {
            inventoryRow.tap()
            if waitFor(app.staticTexts["inventory.total"], 30) { shot(app, "10b-inventory") }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(2)
        }

        let accountRow = app.staticTexts["حسابي"]
        if accountRow.waitForExistence(timeout: 20) {
            accountRow.tap()
            if waitFor(app.navigationBars["حسابي"], 30) { shot(app, "10c-account") }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(2)
        }

        monitorRow.tap()
        let pushed = waitFor(app.navigationBars["المراقبة"], 30)
        XCTAssertTrue(pushed, "المراقبة did not open")
        if pushed { shot(app, "11-monitoring") }

        // the native back gesture: a fast drag in from the very left edge
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 1.0, dy: 0.5))
        start.press(forDuration: 0.02, thenDragTo: end,
                    withVelocity: .fast, thenHoldForDuration: 0.05)
        sleep(2)

        // proof that the screen actually changed: we are back on المزيد
        let backOnMore = monitorRow.waitForExistence(timeout: 15)
        if backOnMore {
            print("EDGE-SWIPE: returned to المزيد")
            shot(app, "12-back-on-more")
        } else {
            print("EDGE-SWIPE: still on المراقبة, using the back button")
            if app.navigationBars.buttons.element(boundBy: 0).exists {
                app.navigationBars.buttons.element(boundBy: 0).tap()
                sleep(2)
            }
            shot(app, "12-back-on-more")
        }

        // السجل, pushed from المزيد
        let logRow = app.staticTexts["السجل"]
        if logRow.waitForExistence(timeout: 20) {
            logRow.tap()
            if waitFor(app.navigationBars["السجل"], 30) { shot(app, "13-log") }
        } else {
            print("SHOT-MISS: السجل row not found on المزيد")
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
