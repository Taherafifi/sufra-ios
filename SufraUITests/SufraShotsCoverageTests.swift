import XCTest

/// Every screen المزيد can push, one picture each, named for the screen it shows.
///
/// Why this exists next to SufraShotsTests: that walk stopped at the first row it could not see.
/// المزيد is a long list and المراقبة sits five sections down, so `waitForExistence` never found it,
/// the walk printed "المزيد never rendered" and returned, and every screen behind it was skipped.
/// Build 17 came out with eleven pictures for that reason.
///
/// This walk does not return early and does not depend on where a row happens to fall:
///   - the order is a fixed list, so the same run produces the same set,
///   - each row is found by the accessibility identifier MoreView gives it, not by its Arabic
///     label, so renaming a title does not silently drop a screen,
///   - the list is scrolled until the row is actually hittable,
///   - a row that cannot be reached is printed as SHOT-MISS and skipped, never fatal.
/// Each picture is named for its screen (more-cashbook, more-archive, ...), not for a position.
final class SufraShotsCoverageTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// (accessibility identifier on المزيد, the name the picture gets), in the order the rows sit.
    private let screens: [(id: String, name: String)] = [
        ("more.officers",         "more-officers"),
        ("more.accounts",         "more-accounts"),
        ("more.handovers",        "more-handovers"),
        ("more.collection",       "more-collection"),
        ("more.misc",             "more-misc"),
        ("more.people",           "more-people"),
        ("more.custodyhandover",  "more-custody-handover"),
        ("more.cashbook",         "more-cashbook"),
        ("more.movement",         "more-new-movement"),
        ("more.spend",            "more-spend"),
        ("more.payrequests",      "more-payment-requests"),
        ("more.members",          "more-members"),
        ("more.statements",       "more-statements"),
        ("more.issues",           "more-issues"),
        ("more.suppliers",        "more-suppliers"),
        ("more.tasks",            "more-tasks"),
        ("more.archive",          "more-archive"),
        ("more.monthclose",       "more-month-close"),
        ("more.closing",          "more-closing"),
        ("more.monitor",          "more-monitoring"),
        ("more.log",              "more-log"),
        ("more.audit",            "more-audit"),
        ("more.references",       "more-references"),
        ("more.guide",            "more-guide"),
        ("more.devicecheck",      "more-device-check"),
        ("more.complaints",       "more-complaints"),
        ("more.account",          "more-my-account"),
        ("more.settings",         "more-settings"),
        ("more.privacy",          "more-privacy"),
        ("more.opening",          "more-opening-balance"),
        ("more.openbooks",        "more-open-books"),
    ]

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

    /// A row of المزيد is a `NavigationLink`, which XCUITest exposes as a button carrying the row's
    /// identifier (MoreView.swift:243-252). The identifier also sits on the row's container, and that
    /// container is never hittable: querying every descendant matched it, so every row in the list
    /// read «never became tappable» while the phone opened the same rows fine.
    private func row(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[id].firstMatch
    }

    /// Scrolls until the row can actually be tapped, so a picture never depends on where a row
    /// happens to fall in the list.
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 12) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.5)
        }
        // a short list can be overshot: come back up before giving up on the row
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeDown()
            Thread.sleep(forTimeInterval: 0.5)
        }
        return element.exists && element.isHittable
    }

    /// True once المزيد's own bar is gone, which means the row pushed a screen.
    private func leftMoreRoot(_ app: XCUIApplication, seconds: Int = 20) -> Bool {
        for _ in 0..<(seconds * 2) {
            if !app.navigationBars["المزيد"].exists { return true }
            Thread.sleep(forTimeInterval: 0.5)
        }
        return false
    }

    /// Back to المزيد, by the navigation bar's back button, or by the native edge swipe if the
    /// screen draws its own bar.
    private func back(_ app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable {
            navBack.tap()
        } else {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 1.0, dy: 0.5))
            start.press(forDuration: 0.02, thenDragTo: end,
                        withVelocity: .fast, thenHoldForDuration: 0.05)
        }
        _ = app.navigationBars["المزيد"].waitForExistence(timeout: 20)
        Thread.sleep(forTimeInterval: 0.8)
    }

    func test01_EveryMoreScreen() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60),
                      "الرئيسية did not render")

        guard app.tapTab("المزيد") else {
            shotMiss("the المزيد tab is not in the tab bar", app)
            return
        }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else {
            shotMiss("المزيد did not open", app)
            return
        }
        Thread.sleep(forTimeInterval: 1.0)

        var taken = 0
        var missed: [String] = []
        for screen in screens {
            let element = row(screen.id, in: app)
            guard reveal(element, in: app) else {
                shotMiss("\(screen.id) never became tappable on المزيد", app)
                missed.append(screen.id)
                continue
            }
            element.tap()
            if leftMoreRoot(app) {
                Thread.sleep(forTimeInterval: 1.2)
                shot(app, screen.name)
                taken += 1
            } else {
                shotMiss("\(screen.id) did not open", app)
                missed.append(screen.id)
            }
            back(app)
        }

        print("SHOT-COVERAGE: \(taken) of \(screens.count) المزيد screens")
        if !missed.isEmpty {
            print("SHOT-COVERAGE-MISSED: \(missed.joined(separator: ", "))")
        }
    }

    /// Back out of a push without assuming which screen we came from.
    private func popBack(_ app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable {
            navBack.tap()
        } else {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.5))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 1.0, dy: 0.5))
            start.press(forDuration: 0.02, thenDragTo: end,
                        withVelocity: .fast, thenHoldForDuration: 0.05)
        }
        Thread.sleep(forTimeInterval: 1.2)
    }

    /// Sheets are dismissed by the drag indicator, not by scrolling their content.
    private func dismissSheet(_ app: XCUIApplication) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.88))
        start.press(forDuration: 0.05, thenDragTo: end,
                    withVelocity: .fast, thenHoldForDuration: 0.1)
        Thread.sleep(forTimeInterval: 1.4)
    }

    /// The pushes that live inside the tabs instead of in المزيد. Same rules as the walk above:
    /// fixed order, identifiers rather than Arabic labels, and a push that cannot be reached is
    /// named in SHOT-MISS with the reason instead of being left silent.
    func test02_TabPushes() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60),
                      "الرئيسية did not render")

        // المشتريات: the price history sheet behind the chart button.
        if app.tapTab("المشتريات", timeout: 20) {
            _ = app.staticTexts["buy.total"].waitForExistence(timeout: 40)
            let prices = app.buttons["buy.prices"]
            if prices.waitForExistence(timeout: 20) {
                prices.tap()
                Thread.sleep(forTimeInterval: 1.6)
                shot(app, "tab-price-history")
                dismissSheet(app)
            } else {
                shotMiss("tab-price-history, the buy.prices button is not on المشتريات", app)
            }
        } else {
            shotMiss("tab-price-history, the المشتريات tab is not in the tab bar", app)
        }
        shotMiss("tab-buy-detail, purchase rows carry no accessibility identifier, so a row cannot be opened by name without fixtures", app)

        // المخزون: the stocktake push. The stock detail rows have no identifier either.
        if app.tapTab("المخزون", timeout: 20) {
            _ = app.staticTexts["inventory.total"].waitForExistence(timeout: 40)
            let stocktake = app.buttons["inventory.stocktake"]
            if reveal(stocktake, in: app) {
                stocktake.tap()
                Thread.sleep(forTimeInterval: 2.0)
                shot(app, "tab-stocktake")
                popBack(app)
            } else {
                shotMiss("tab-stocktake, inventory.stocktake never became tappable", app)
            }
        } else {
            shotNote("tab-stocktake, the المخزون tab is not in the tab bar, the simple layout drops it")
        }
        shotMiss("tab-stock-detail, stock rows carry no accessibility identifier, so a row cannot be opened by name without fixtures", app)

        // الوجبات: the meal plan push behind the المزيد menu, then the new-meal form.
        if app.tapTab("الوجبات", timeout: 20) {
            _ = app.staticTexts["meal.cost"].waitForExistence(timeout: 40)

            let more = app.buttons["meals.more"]
            if more.waitForExistence(timeout: 20) {
                more.tap()
                let plan = app.buttons["الجدول"]
                if plan.waitForExistence(timeout: 15) {
                    plan.tap()
                    Thread.sleep(forTimeInterval: 2.0)
                    shot(app, "tab-meal-plan")
                    popBack(app)
                } else {
                    shotMiss("tab-meal-plan, the الجدول row is not in the meals menu", app)
                }
            } else {
                shotMiss("tab-meal-plan, the meals.more menu is not on الوجبات", app)
            }

            let add = app.buttons["meal.add"]
            if add.waitForExistence(timeout: 20) {
                add.tap()
                Thread.sleep(forTimeInterval: 1.8)
                shot(app, "tab-meal-new")
                dismissSheet(app)
            } else {
                shotMiss("tab-meal-new, the meal.add button is not on الوجبات", app)
            }
        } else {
            shotMiss("tab-meal-plan, the الوجبات tab is not in the tab bar", app)
        }

        // The officer page, its statement and its payment sheet are photographed by
        // SufraShotsTests.test03_OfficerPage, which relaunches the app in the officer role.
        print("SHOT-COVERAGE-NOTE: officer page shots come from SufraShotsTests.test03_OfficerPage")
    }
}
