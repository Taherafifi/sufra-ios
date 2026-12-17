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

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: \(name)")
    }

    private func row(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Scrolls until the row can actually be tapped, so a picture never depends on where a row
    /// happens to fall in the list.
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 12) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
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

        let moreTab = app.tabBars.buttons["المزيد"]
        guard moreTab.waitForExistence(timeout: 30) else {
            print("SHOT-MISS: the المزيد tab is not in the tab bar")
            return
        }
        moreTab.tap()
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else {
            print("SHOT-MISS: المزيد did not open")
            return
        }
        Thread.sleep(forTimeInterval: 1.0)

        var taken = 0
        var missed: [String] = []
        for screen in screens {
            let element = row(screen.id, in: app)
            guard reveal(element, in: app) else {
                print("SHOT-MISS: \(screen.id) never became tappable on المزيد")
                missed.append(screen.id)
                continue
            }
            element.tap()
            if leftMoreRoot(app) {
                Thread.sleep(forTimeInterval: 1.2)
                shot(app, screen.name)
                taken += 1
            } else {
                print("SHOT-MISS: \(screen.id) did not open")
                missed.append(screen.id)
            }
            back(app)
        }

        print("SHOT-COVERAGE: \(taken) of \(screens.count) المزيد screens")
        if !missed.isEmpty {
            print("SHOT-COVERAGE-MISSED: \(missed.joined(separator: ", "))")
        }
    }
}
