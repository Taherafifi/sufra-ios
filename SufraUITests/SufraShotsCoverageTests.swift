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

    /// Every screen this run claims to photograph and could not. The suite's own name is the claim,
    /// so a miss is a failure, not a line in the log: build 17 came out with eleven pictures and a
    /// green test, and the review gate took it (item 254).
    private var missed: [String] = []

    private func miss(_ why: String) {
        print("SHOT-MISS: " + why)
        missed.append(why)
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

    /// A row of المزيد is a `NavigationLink`, which XCUITest exposes as a button carrying the row's
    /// identifier (MoreView.swift:243-252). The identifier also sits on the row's container, and that
    /// container is never hittable: querying every descendant matched it, so every row in the list
    /// read «never became tappable» while the phone opened the same rows fine.
    private func row(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons[id].firstMatch
    }

    /// Scrolls until the row can actually be tapped, so a picture never depends on where a row
    /// happens to fall in the list.
    /// A toolbar item sits in the navigation bar's own tree, and `app.buttons` does not always
    /// reach it: meals.more and meal.add were read as «not on الوجبات» while both were on screen.
    private func control(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let inBar = app.navigationBars.buttons[id].firstMatch
        if inBar.exists { return inBar }
        // a Menu is not always a button: in a toolbar it can carry its own element type
        let anyInBar = app.navigationBars.descendants(matching: .any)[id].firstMatch
        if anyInBar.exists { return anyInBar }
        let any = app.descendants(matching: .any)[id].firstMatch
        if any.exists { return any }
        return app.buttons[id].firstMatch
    }

    /// The job log only carries the step's own `grep` of test.log, so a `print` never reaches it -
    /// the assertion message is the one channel a miss is read through. Everything a miss needs to
    /// explain itself goes in there: which bars are up, whether the row is still on the list, and
    /// which buttons the screen is showing.
    private func onScreen(_ app: XCUIApplication) -> String {
        let bars = app.navigationBars.allElementsBoundByIndex
            .map { $0.identifier.isEmpty ? "(بلا اسم)" : $0.identifier }
            .joined(separator: " + ")
        let buttons = app.buttons.allElementsBoundByIndex
            .map { $0.identifier }
            .filter { !$0.isEmpty }
            .prefix(14)
            .joined(separator: ",")
        return "bars: [\(bars)] | buttons: [\(buttons)]"
    }

    /// What is actually on the screen, by identifier, when a control the walk expects is not there.
    private func why(_ what: String, in app: XCUIApplication) {
        let ids = app.buttons.allElementsBoundByIndex
            .map { $0.identifier }
            .filter { !$0.isEmpty }
        print("SHOT-WHY: \(what); buttons on screen: [\(ids.joined(separator: ", "))]")
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 12) -> Bool {
        // «hittable» is not enough: a row parked under the navigation bar or the tab bar reports
        // itself hittable and swallows the tap on the bar, so the bar keeps its name, the row stays
        // on the list, and the walk reads it as «did not open». That is exactly what run #180
        // reported for الصرف، مراجعة الأرقام، المراجع and الدليل - row on the list, hittable, bar
        // unchanged. A row is only reachable when it sits clear of both bars.
        func reachable() -> Bool {
            guard element.exists, element.isHittable else { return false }
            let row = element.frame
            let window = app.frame
            return row.minY > window.minY + 70 && row.maxY < window.maxY - 140
        }
        for _ in 0..<tries {
            if reachable() { return true }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.5)
        }
        // a short list can be overshot: come back up before giving up on the row
        for _ in 0..<tries {
            if reachable() { return true }
            app.swipeDown()
            Thread.sleep(forTimeInterval: 0.5)
        }
        // السجل came back «never became tappable» in runs #184 and #191 while its neighbours opened,
        // and its row was on the list every time. A row with a real frame is worth a tap even when
        // the system will not call it hittable - tapRow taps by coordinate, which does not ask. If
        // the tap does nothing the miss then says «did not open», which is the truth.
        return element.exists && element.frame.width > 1 && element.frame.height > 1
    }

    /// Taps a row where it is clear of the two bars: near its bottom when it sits under the
    /// navigation bar, near its top when it sits under the tab bar, its centre otherwise.
    private func tapRow(_ element: XCUIElement, in app: XCUIApplication) {
        guard element.exists else { return }
        let row = element.frame
        let window = app.frame
        var dy = 0.5
        if row.minY < window.minY + 70 { dy = 0.8 }
        if row.maxY > window.maxY - 140 { dy = 0.2 }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dy)).tap()
    }

    /// Closes whatever sheet is up, by the sheet's own «تم» where it has one. A swipe is read as a
    /// scroll on some of these screens and leaves the sheet open, and every push after it is then
    /// looked for through an open sheet: run 50473331979 opened the purchase detail, swiped, the
    /// sheet stayed, and المخزون and الوجبات were both reported missing behind it.
    private func closeSheet(_ app: XCUIApplication) -> Bool {
        for _ in 0..<4 {
            if sheetIsGone(app) { return true }
            let done = app.buttons["تم"]
            if done.exists && done.isHittable {
                // a coordinate tap: `tap()` asks the accessibility layer to scroll the button into
                // view first, and on a SwiftUI sheet that call comes back kAXErrorCannotComplete
                done.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            } else {
                dismissSheet(app)
            }
            Thread.sleep(forTimeInterval: 1.4)
        }
        return sheetIsGone(app)
    }

    /// A sheet is up while its «تم» is on screen: these sheets all carry one, and the screens behind
    /// them do not.
    private func sheetIsGone(_ app: XCUIApplication) -> Bool {
        !app.buttons["تم"].exists
    }

    /// How many rows the screen gives a name to under `prefix`. A miss that says 0 is a screen
    /// problem; a miss that says 3 is a walk problem.
    private func namedRows(_ prefix: String, in app: XCUIApplication) -> Int {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            .count
    }

    /// The name of the first row on the screen that carries `prefix`, taken as a string. The row is
    /// then looked up by that exact name and not by its position: a query bound by position resolves
    /// to whatever sits at that position when the tap is synthesised, and run 50476324299 tapped the
    /// nav bar's «المزيد» instead of a purchase row for exactly that reason.
    private func firstName(_ prefix: String, in app: XCUIApplication) -> String? {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
            .allElementsBoundByIndex
            .map { $0.identifier }
            .first { !$0.isEmpty }
    }

    /// The row itself, by its own name.
    private func namedRow(_ prefix: String, in app: XCUIApplication) -> XCUIElement? {
        guard let id = firstName(prefix, in: app) else { return nil }
        let row = app.descendants(matching: .any)[id].firstMatch
        return row.exists ? row : nil
    }

    /// Taps a control where it stands, without asking the accessibility layer to scroll it into
    /// view first. `element.tap()` on a SwiftUI toolbar button comes back kAXErrorCannotComplete on
    /// the simulator — the whole of test02 died there on `meals.more` in run 50478859631 — while a
    /// coordinate tap at the same point goes through.
    private func hit(_ element: XCUIElement, in app: XCUIApplication) {
        guard element.exists else { return }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }

    /// True once المزيد's own bar is gone, which means the row pushed a screen.
    private func leftMoreRoot(_ app: XCUIApplication, seconds: Int = 45) -> Bool {
        for _ in 0..<(seconds * 2) {
            // المزيد's own bar gone is the plain signal. The second one is the push's back button:
            // a screen that sets no title keeps a bar whose identifier is empty, and then the root
            // bar's name is the only thing that moved.
            if !app.navigationBars["المزيد"].exists { return true }
            if app.navigationBars.buttons["المزيد"].exists { return true }
            Thread.sleep(forTimeInterval: 0.5)
        }
        let bars = app.navigationBars.allElementsBoundByIndex
            .map { $0.identifier.isEmpty ? "(بلا اسم)" : $0.identifier }
            .joined(separator: ", ")
        print("SHOT-WHY: still on المزيد after \(seconds)s, bars on screen: [\(bars)]")
        return false
    }

    /// Back to المزيد, by the navigation bar's back button, or by the native edge swipe if the
    /// screen draws its own bar.
    private func back(_ app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable {
            hit(navBack, in: app)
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
            miss("the المزيد tab is not in the tab bar")
            return
        }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else {
            miss("المزيد did not open")
            return
        }
        Thread.sleep(forTimeInterval: 1.0)

        var taken = 0
        for screen in screens {
            var element = row(screen.id, in: app)
            if !reveal(element, in: app) {
                // «never became tappable» is not the same as «not on the screen»: run #58 lost
                // more.log after المراقبة pushed and popped, because the list came back scrolled
                // past it. Come back to the top of المزيد and walk down once more before calling
                // it a miss.
                for _ in 0..<12 {
                    app.swipeDown()
                    Thread.sleep(forTimeInterval: 0.3)
                }
                element = row(screen.id, in: app)
                if !reveal(element, in: app) {
                    miss("\(screen.id) never became tappable on المزيد [\(onScreen(app))]")
                    continue
                }
            }
            // reveal() ends on a swipe, and a tap that lands while the list is still coasting is
            // read as «stop scrolling», not as a tap on the row. Run #171 lost five rows that way
            // and run #174 lost four others, only one of them the same - the set moves with the
            // scroll, not with the row. So: let it settle, tap, and tap once more if nothing moved.
            Thread.sleep(forTimeInterval: 0.9)
            tapRow(element, in: app)
            if !leftMoreRoot(app, seconds: 15), element.exists, element.isHittable {
                print("SHOT-WHY: \(screen.id) took the first tap without pushing, tapping again")
                tapRow(element, in: app)
            }
            if leftMoreRoot(app, seconds: 30) {
                Thread.sleep(forTimeInterval: 1.2)
                shot(app, screen.name)
                taken += 1
            } else {
                let rowState = element.exists
                    ? (element.isHittable ? "على القايمة وقابل للضغط" : "على القايمة ومش قابل للضغط")
                    : "اتشال من القايمة"
                miss("\(screen.id) did not open [row: \(rowState) | \(onScreen(app))]")
            }
            back(app)
        }

        print("SHOT-COVERAGE: \(taken) of \(screens.count) المزيد screens")
        XCTAssertTrue(missed.isEmpty,
                      "the walk claims one picture of every screen المزيد can push, and \(missed.count) were not taken: "
                      + missed.joined(separator: " | "))
    }

    /// The suppliers sheet: the list prints what a supplier is owed on his row, and his own sheet
    /// has to print the same money. Two pictures, so the two figures can be read side by side —
    /// before this, the row said 600 for a supplier and his sheet said 0.
    func test03_SupplierSheet() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60),
                      "الرئيسية did not render")

        guard app.tapTab("المزيد"), app.navigationBars["المزيد"].waitForExistence(timeout: 30) else {
            miss("المزيد did not open, so the suppliers sheet cannot be reached")
            return
        }
        Thread.sleep(forTimeInterval: 1.0)

        let suppliersRow = row("more.suppliers", in: app)
        guard reveal(suppliersRow, in: app) else {
            miss("more.suppliers never became tappable on المزيد [\(onScreen(app))]")
            return
        }
        Thread.sleep(forTimeInterval: 0.9)
        tapRow(suppliersRow, in: app)
        guard leftMoreRoot(app, seconds: 30) else {
            miss("الموردين did not open [\(onScreen(app))]")
            return
        }
        Thread.sleep(forTimeInterval: 1.6)
        shot(app, "more-suppliers")

        if let supplier = namedRow("supplier.row.", in: app), reveal(supplier, in: app) {
            // the card itself has no gesture: his sheet opens from «حساب المورد وحركاته», and the
            // row identifier only says which card to look at
            if let open = namedRow("supplier.open.", in: app) {
                hit(open, in: app)
            } else {
                let target = namedRow("supplier.row.", in: app) ?? supplier
                target.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).tap()
            }
            // the sheet is up only when its own «تم» is: run 50478859631 took a picture called
            // supplier-sheet that was the list, because the tap opened nothing and nothing said so
            if app.buttons["تم"].waitForExistence(timeout: 12) {
                Thread.sleep(forTimeInterval: 1.4)
                shot(app, "supplier-sheet")
                if !closeSheet(app) {
                    miss("supplier-sheet, the supplier's sheet did not close")
                }
            } else {
                miss("supplier-sheet, tapping the supplier row opened no sheet [\(onScreen(app))]")
            }
        } else {
            miss("supplier-sheet, no row on الموردين carries a supplier.row. identifier"
                 + " [rows: \(namedRows("supplier.row.", in: app)) | \(onScreen(app))]")
        }

        XCTAssertTrue(missed.isEmpty,
                      "the suppliers sheet could not be photographed: " + missed.joined(separator: " | "))
    }

    /// Back out of a push without assuming which screen we came from.
    private func popBack(_ app: XCUIApplication) {
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if navBack.exists && navBack.isHittable {
            hit(navBack, in: app)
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

    /// A sheet that stays up is worse than a miss: run #180 dragged once, the price sheet on
    /// المشتريات did not move, and المخزون and الوجبات were then hunted on the wrong screen - all
    /// three tab misses were measured there. So a sheet with a known bar is dismissed until its
    /// bar is gone, and the walk stops if it never goes.
    /// The bar's name is the sheet's own title, not the pair of bars the diagnostic prints: run #191
    /// passed «تاريخ الأسعار/المشتريات» here, no bar has that name, and the loop returned before it
    /// ever dragged - so the sheet stayed up and both tabs after it were hunted through it. The
    /// check is the sheet's bar gone AND the screen behind it reachable again.
    @discardableResult
    private func dismissSheet(_ app: XCUIApplication, titled title: String,
                              backTo marker: XCUIElement) -> Bool {
        for _ in 0..<5 {
            if !app.navigationBars[title].exists && marker.isHittable { return true }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
            start.press(forDuration: 0.05, thenDragTo: end,
                        withVelocity: .fast, thenHoldForDuration: 0.1)
            Thread.sleep(forTimeInterval: 1.2)
        }
        return !app.navigationBars[title].exists && marker.isHittable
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
        if app.tapTab("المشتريات", timeout: 20),
           app.staticTexts["buy.total"].waitForExistence(timeout: 40) {
            let prices = app.buttons["buy.prices"]
            if prices.waitForExistence(timeout: 20) {
                hit(prices, in: app)
                Thread.sleep(forTimeInterval: 1.6)
                shot(app, "tab-price-history")
                // The sheet closes with «تم». The walk used to look for a bar titled
                // «تاريخ الأسعار/المشتريات» while the sheet's bar says «تاريخ الأسعار», so the
                // check found no bar, called the sheet closed, and every push after it was looked
                // for through an open sheet - which is why the two rows below were declared gaps
                // instead of screenshots. Close it by its own button, then check its own bar.
                if !closeSheet(app) {
                    // no return: the assertion at the end is what fails the test, and an early exit
                    // would turn a miss into a green run - the thing item 254 exists to stop.
                    miss("tab-price-history, the price sheet did not close, so the tabs after it cannot be reached")
                }
            } else {
                miss("tab-price-history, the buy.prices button is not on المشتريات")
            }
        } else {
            miss("tab-price-history, المشتريات tab is not in the tab bar [\(onScreen(app))]")
        }

        // المشتريات: a purchase row opens its own detail. The row is named `buy.row.<id>`, so the
        // walk opens whichever row the demo has instead of needing a fixture.
        if app.tapTab("المشتريات", timeout: 20),
           app.staticTexts["buy.total"].waitForExistence(timeout: 40) {
            if let row = namedRow("buy.row.", in: app), reveal(row, in: app) {
                // looked up again after the scroll: the row that was found first may have moved off
                let target = namedRow("buy.row.", in: app) ?? row
                tapRow(target, in: app)
                Thread.sleep(forTimeInterval: 1.8)
                shot(app, "tab-buy-detail")
                if !closeSheet(app) {
                    miss("tab-buy-detail, the purchase detail sheet did not close, so the tabs after it cannot be reached")
                }
            } else {
                miss("tab-buy-detail, no row on المشتريات carries a buy.row. identifier"
                     + " [rows: \(namedRows("buy.row.", in: app)) | \(onScreen(app))]")
            }
        } else {
            miss("tab-buy-detail, المشتريات tab is not in the tab bar [\(onScreen(app))]")
        }

        // المخزون: the stocktake push. The stock detail rows have no identifier either.
        if app.tapTab("المخزون", timeout: 20),
           app.staticTexts["inventory.total"].waitForExistence(timeout: 40) {
            let stocktake = app.buttons["inventory.stocktake"]
            _ = stocktake.waitForExistence(timeout: 40)
            if reveal(stocktake, in: app) {
                hit(stocktake, in: app)
                Thread.sleep(forTimeInterval: 2.0)
                shot(app, "tab-stocktake")
                popBack(app)
            } else {
                why("المخزون did not offer inventory.stocktake", in: app)
                miss("tab-stocktake, inventory.stocktake never became tappable [\(onScreen(app))]")
            }
        } else {
            miss("tab-stocktake, either the المخزون tab is not in the tab bar or inventory.total is not on it [\(onScreen(app))]")
        }

        // المخزون: a stock row opens the rows that made the total. Named `inventory.row.<item>`.
        if app.tapTab("المخزون", timeout: 20),
           app.staticTexts["inventory.total"].waitForExistence(timeout: 40) {
            if let row = namedRow("inventory.row.", in: app), reveal(row, in: app) {
                let target = namedRow("inventory.row.", in: app) ?? row
                tapRow(target, in: app)
                Thread.sleep(forTimeInterval: 1.8)
                shot(app, "tab-stock-detail")
                if !closeSheet(app) {
                    miss("tab-stock-detail, the stock detail sheet did not close")
                }
            } else {
                miss("tab-stock-detail, no row on المخزون carries an inventory.row. identifier"
                     + " [rows: \(namedRows("inventory.row.", in: app)) | \(onScreen(app))]")
            }
        } else {
            miss("tab-stock-detail, المخزون tab is not in the tab bar [\(onScreen(app))]")
        }

        // الوجبات: the meal plan push behind the المزيد menu, then the new-meal form.
        if app.tapTab("الوجبات", timeout: 20),
           app.staticTexts["meal.cost"].waitForExistence(timeout: 40) {

            let more = control("meals.more", in: app)
            if more.waitForExistence(timeout: 20) {
                hit(more, in: app)
                let plan = app.buttons["الجدول"]
                if plan.waitForExistence(timeout: 15) {
                    hit(plan, in: app)
                    Thread.sleep(forTimeInterval: 2.0)
                    shot(app, "tab-meal-plan")
                    popBack(app)
                } else {
                    miss("tab-meal-plan, the الجدول row is not in the meals menu")
                }
            } else {
                why("الوجبات did not offer meals.more", in: app)
                miss("tab-meal-plan, the meals.more menu is not on الوجبات [\(onScreen(app))]")
            }

            let add = control("meal.add", in: app)
            if add.waitForExistence(timeout: 20) {
                hit(add, in: app)
                Thread.sleep(forTimeInterval: 1.8)
                shot(app, "tab-meal-new")
                dismissSheet(app)
            } else {
                why("الوجبات did not offer meal.add", in: app)
                miss("tab-meal-new, the meal.add button is not on الوجبات [\(onScreen(app))]")
            }
        } else {
            miss("tab-meal-plan, either the الوجبات tab is not in the tab bar or meal.cost is not on it [\(onScreen(app))]")
        }

        // The officer page, its statement and its payment sheet are photographed by
        // SufraShotsTests.test03_OfficerPage, which relaunches the app in the officer role.
        print("SHOT-COVERAGE-NOTE: officer page shots come from SufraShotsTests.test03_OfficerPage")
        XCTAssertTrue(missed.isEmpty,
                      "the tab pushes the walk claims to photograph and could not: "
                      + missed.joined(separator: " | "))
    }
}
