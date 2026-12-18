import XCTest

/// Walks every screen in demo mode and attaches a real screenshot of it. No
/// account, no network: the app seeds its own sample battalion (DemoData).
/// The build exports these attachments as the PNGs that go to the user.
final class SufraShotsTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// A picture the walk promised and did not take. It fails the test: a missing picture means a
    /// screen or a figure did not appear, and a line in the log is a note nobody reads. Two sites
    /// stay notes on purpose (a deliberate duplicate-avoidance and a layout that drops the tab by
    /// design) and say so where they are.
    private func shotMiss(_ reason: String, _ app: XCUIApplication,
                          file: StaticString = #filePath, line: UInt = #line) {
        print("SHOT-MISS: \(reason)")
        // the tree, once: a figure that is not in it is not a rendering delay, and guessing why
        // costs a whole run. Printed next to the reason so one log line answers «why not».
        print("SHOT-TREE: \(reason)\n\(app.debugDescription)")
        XCTFail("SHOT-MISS: " + reason, file: file, line: line)
    }

    /// A shot that is not expected in this build, with the reason it is not.
    private func shotNote(_ reason: String) {
        print("SHOT-MISS (by design): \(reason)")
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

        XCTAssertTrue(app.tabButton("المشتريات", timeout: 30) != nil, "tab bar missing")

        // اليومية is no longer a tab by decision: الرئيسية pushes it.
        let dayClose = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        if reveal(dayClose, in: app) {
            dayClose.tap()
        } else {
            shotMiss("home.dayclose shortcut never became tappable", app)
        }
        // day.net still exists (QuietHead's trailingID on the "حركة اليوم" band), but that band sits
        // below the fold, and a row that is not on screen is not in the accessibility tree, so a
        // staticTexts lookup for it never matched. The screen's own root is the honest proof that
        // the push landed.
        let dayRoot = app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
        if dayRoot.waitForExistence(timeout: 60) { shot(app, "03-today") }
        else { shotMiss("day.root did not render behind home.dayclose", app) }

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
            shotMiss("day.count never became tappable", app)
            shot(app, "04-closing-with-shortfall-missing")
        }

        // الميزان sits below the closing block. Wait for its own heading before the picture: two
        // blind swipes that do not move the page produce a second copy of 04 under a different name,
        // which is what 04 and 05 were in build 25.
        let balance = app.staticTexts["الميزان"].firstMatch
        var sawBalance = false
        for _ in 1...4 {
            app.swipeUp()
            sleep(1)
            if balance.exists && balance.isHittable { sawBalance = true; break }
        }
        if sawBalance {
            shot(app, "05-balance")
        } else {
            shotNote("الميزان never came on screen, so 05-balance would be a second copy of 04")
        }

        // back to الرئيسية, then the tabs in their new order
        if app.navigationBars.buttons.element(boundBy: 0).exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(2)
        } else {
            shotMiss("no back button out of تقفيل اليوم", app)
        }

        // المشتريات: the list, one receipt photo, and the price history sheet.
        app.tapTab("المشتريات")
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
            // buy.prices is a ToolbarItem Button carrying that identifier; it is still there, but
            // the navigationBars.buttons query missed it after the receipt sheet was dismissed, so
            // ask for the button anywhere in the app instead of only inside the bar.
            let prices = app.buttons["buy.prices"]
            if prices.waitForExistence(timeout: 20) {
                prices.tap()
                sleep(2)
                shot(app, "08-price-history")
                if app.buttons["تم"].exists { app.buttons["تم"].tap() }
                sleep(1)
            } else {
                shotMiss("buy.prices not found in the navigation bar", app)
            }
        }

        // الوجبات
        app.tapTab("الوجبات")
        if waitFor(app.staticTexts["meal.cost"]) { shot(app, "09-meals") }
        else { shotMiss("meal.cost did not render on the meals tab", app) }

        // المخزون is its own tab now
        app.tapTab("المخزون")
        if waitFor(app.staticTexts["inventory.total"], 30) { shot(app, "09b-inventory") }
        else { shotMiss("inventory.total did not render on the stock tab", app) }

        // المزيد → المراقبة (a pushed screen), then back with the edge swipe
        app.tapTab("المزيد")
        let monitorRow = app.staticTexts["المراقبة"]
        guard waitFor(monitorRow, 30) else {
            shotMiss("المزيد never rendered", app)
            return
        }
        shot(app, "10-more")

        // الضباط: the roster, pushed from المزيد's first group
        let officersRow = app.staticTexts["الضباط"]
        if officersRow.waitForExistence(timeout: 20) {
            officersRow.tap()
            if waitFor(app.navigationBars["الضباط"], 30) { shot(app, "10d-officers") }
            else { shotMiss("الضباط did not open", app) }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(2)
        } else {
            shotMiss("الضباط row not found on المزيد", app)
        }

        // الصرف: the issue screen and its balance
        let issuesRow = app.staticTexts["الصرف"]
        if issuesRow.waitForExistence(timeout: 20) {
            issuesRow.tap()
            if waitFor(app.navigationBars["الصرف"], 30) { shot(app, "10e-issues") }
            else { shotMiss("الصرف did not open", app) }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(2)
        } else {
            shotMiss("الصرف row not found on المزيد", app)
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
            shotMiss("السجل row not found on المزيد", app)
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

