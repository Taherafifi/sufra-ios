import XCTest

/// The screens the other suites could not reach, and the four write paths, on a branch of their own.
///
/// Everything here runs in demo mode (`SUFRA_DEMO=1`): the app seeds its own battalion and a write
/// lands in that local document (`AppModel.applyDemo`), so no real battalion and no secret is
/// touched. A screen that does not come up is reported with a picture and a `SHOT-MISS` line; the
/// four write paths assert what has to be true and keep a picture either way, so a defect shows up
/// as a failure with evidence rather than as a silent skip.

// MARK: - shared plumbing

private func demoApp(_ role: String = "owner") -> XCUIApplication {
    let app = XCUIApplication()
    app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
    app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
    app.launchEnvironment["SUFRA_DEMO"] = "1"
    app.launchEnvironment["SUFRA_DEMO_ROLE"] = role
    return app
}

private func snap(_ app: XCUIApplication, _ name: String, _ test: XCTestCase) {
    let attachment = XCTAttachment(screenshot: app.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    test.add(attachment)
    print("SHOT: \(name)")
}

private func miss(_ name: String, _ why: String) {
    print("SHOT-MISS: \(name), \(why)")
}

private func waitFor(_ element: XCUIElement, _ seconds: TimeInterval = 20) -> Bool {
    element.waitForExistence(timeout: seconds)
}

/// The app draws its own bottom bar, so `app.tabBars` is empty; each tab is a plain button carrying
/// «tab.<title>» (DesignedTabBar). The bar never scrolls, so a tap that is not reported hittable goes
/// through its own centre instead of the system's scroll-to-visible.
@discardableResult
private func tapTab(_ title: String, in app: XCUIApplication, timeout: TimeInterval = 20) -> Bool {
    let custom = app.buttons["tab." + title]
    var tab: XCUIElement?
    if custom.waitForExistence(timeout: timeout) {
        tab = custom
    } else {
        let system = app.tabBars.buttons[title]
        tab = system.waitForExistence(timeout: 3) ? system : nil
    }
    guard let found = tab else { return false }
    if found.isHittable {
        found.tap()
    } else {
        found.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    return true
}

/// A slow walk down a long screen: a full-speed swipe can carry the list past the card between two
/// looks, which is how «مدين لمين» read as missing while it was on screen the whole time.
@discardableResult
private func scrollTo(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 10) -> Bool {
    for _ in 0..<tries {
        if element.exists && element.isHittable { return true }
        app.swipeUp(velocity: .slow)
        Thread.sleep(forTimeInterval: 0.8)
    }
    return element.exists && element.isHittable
}

/// Home's «تقفيل اليوم» tile. The identifier sits on a Button inside the one List row that holds the
/// whole shortcuts grid, and a tap at that element's own centre is synthesized without anything
/// opening (runs #40 and #41). The visible label has a small frame of its own, so it is tapped first.
@discardableResult
private func openDayClose(in app: XCUIApplication) -> Bool {
    let label = app.staticTexts["تقفيل اليوم"].firstMatch
    if label.waitForExistence(timeout: 5), label.isHittable {
        label.tap()
        return true
    }
    let tile = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
    guard tile.exists, tile.isHittable else { return false }
    tile.tap()
    return true
}

/// One of home's shortcut tiles, tapped by its own label for the same reason as above.
@discardableResult
private func tapHomeTile(_ title: String, in app: XCUIApplication) -> Bool {
    let label = app.staticTexts[title].firstMatch
    guard label.waitForExistence(timeout: 10) else { return false }
    guard scrollTo(label, in: app, tries: 6) else { return false }
    label.tap()
    return true
}

/// A button in a navigation bar. XCUITest asks the system to scroll it into view before tapping,
/// and on this bar that action dies with `kAXErrorCannotComplete` (run #42: eight times, always on
/// `meals.more`, never on another bar button). A coordinate tap on the element's own frame asks for
/// no scroll at all.
@discardableResult
private func tapBarButton(_ id: String, in app: XCUIApplication, timeout: TimeInterval = 20) -> Bool {
    let button = app.buttons[id].firstMatch
    guard button.waitForExistence(timeout: timeout) else { return false }
    button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    return true
}

// MARK: - the screens

final class CoverageBatchTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// تقفيل اليوم: the screen behind the home tile, its drawer card, and «الميزان» under it. Runs
    /// #40 and #41 never got here, so nothing in the build so far has a picture of it.
    ///
    /// Three attempts are tried in order and each one is photographed, because the tile sits above
    /// the floating bar and a single failed tap does not say which part of it missed: a plain tap on
    /// the tile's own identifier, a tap on its visible label, then one swipe up and the tile again.
    func test01_DayCloseScreen() throws {
        let app = demoApp()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"], 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        let tile = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        let label = app.staticTexts["تقفيل اليوم"].firstMatch
        let dayRoot = app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
        let tileFrame = tile.exists ? "\(tile.frame)" : "—"
        let labelFrame = label.exists ? "\(label.frame)" : "—"
        print("DAYCLOSE tile frame: \(tileFrame) label frame: \(labelFrame)")

        // ١ — the tile's own identifier, a plain tap
        if tile.exists { tile.tap() }
        var opened = dayRoot.waitForExistence(timeout: 15)
        print("DAYCLOSE attempt 1 tile.tap: \(opened) navbars: \(app.navigationBars.allElementsBoundByIndex.map { $0.identifier })")
        snap(app, "dayclose-1-tile-tap", self)

        // ٢ — the visible label, the way the meals menu is opened
        if !opened, label.exists {
            label.tap()
            opened = dayRoot.waitForExistence(timeout: 15)
            print("DAYCLOSE attempt 2 label.tap: \(opened) navbars: \(app.navigationBars.allElementsBoundByIndex.map { $0.identifier })")
            snap(app, "dayclose-2-label-tap", self)
        }

        // ٣ — one swipe up, then whichever of the two is still on screen
        if !opened {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 1)
            let moved = tile.exists ? "\(tile.frame)" : "—"
            print("DAYCLOSE after swipeUp tile frame: \(moved)")
            if tile.exists {
                tile.tap()
                opened = dayRoot.waitForExistence(timeout: 15)
                print("DAYCLOSE attempt 3 swipe+tile: \(opened)")
            } else if label.exists {
                label.tap()
                opened = dayRoot.waitForExistence(timeout: 15)
                print("DAYCLOSE attempt 3 swipe+label: \(opened)")
            }
            snap(app, "dayclose-3-after-swipe", self)
        }

        if opened {
            snap(app, "coverage-03-today", self)
        } else {
            snap(app, "coverage-03-today-missing", self)
            miss("coverage-03-today", "day.root did not render after three attempts")
        }
        let cash = app.descendants(matching: .any).matching(identifier: "day.cash").firstMatch
        print("day.cash present: \(cash.exists), label: \(cash.exists ? cash.label : "—")")

        let balance = app.staticTexts["الميزان"].firstMatch
        if scrollTo(balance, in: app, tries: 6) {
            snap(app, "coverage-05-balance", self)
        } else {
            miss("coverage-05-balance", "الميزان never came on screen")
        }
    }

    /// المشتريات، الوجبات، المخزون after the first tab tap — the three screens the shots suite lost
    /// when its second tab tap stopped switching — plus the stocktake push behind المخزون.
    func test02_TabScreensAndStocktake() throws {
        let app = demoApp()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"], 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }

        if tapTab("المشتريات", in: app) {
            if waitFor(app.staticTexts["buy.total"], 40) {
                snap(app, "coverage-tab-purchases", self)
            } else {
                snap(app, "coverage-tab-purchases-missing", self)
                miss("coverage-tab-purchases", "buy.total did not render")
            }
        } else {
            miss("coverage-tab-purchases", "the المشتريات tab is not in the bar")
        }

        if tapTab("الوجبات", in: app) {
            if waitFor(app.staticTexts["meal.cost"], 40) {
                snap(app, "coverage-tab-meals", self)
            } else {
                snap(app, "coverage-tab-meals-missing", self)
                miss("coverage-tab-meals", "meal.cost did not render")
            }
        } else {
            miss("coverage-tab-meals", "the الوجبات tab is not in the bar")
        }

        if tapTab("المخزون", in: app) {
            if waitFor(app.staticTexts["inventory.total"], 40) {
                snap(app, "coverage-tab-inventory", self)
                let stocktake = app.buttons["inventory.stocktake"].firstMatch
                if scrollTo(stocktake, in: app) {
                    stocktake.tap()
                    Thread.sleep(forTimeInterval: 2.0)
                    if waitFor(app.descendants(matching: .any).matching(identifier: "stocktake.root").firstMatch, 30) {
                        snap(app, "coverage-tab-stocktake", self)
                    } else {
                        snap(app, "coverage-tab-stocktake-missing", self)
                        miss("coverage-tab-stocktake", "the push did not render stocktake.root")
                    }
                } else {
                    miss("coverage-tab-stocktake", "inventory.stocktake never became tappable")
                }
            } else {
                snap(app, "coverage-tab-inventory-missing", self)
                miss("coverage-tab-inventory", "inventory.total did not render")
            }
        } else {
            miss("coverage-tab-inventory", "the المخزون tab is not in the bar")
        }
    }

    /// الجدول (the meal plan) behind الوجبات's menu, and the new-meal form behind its +.
    func test03_MealPlanAndNewMeal() throws {
        let app = demoApp()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"], 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard tapTab("الوجبات", in: app) else {
            XCTFail("the الوجبات tab is not in the bar")
            return
        }
        _ = waitFor(app.staticTexts["meal.cost"], 40)

        if tapBarButton("meals.more", in: app) {
            let plan = app.buttons["الجدول"].firstMatch
            if plan.waitForExistence(timeout: 15) {
                plan.tap()
                Thread.sleep(forTimeInterval: 2.0)
                snap(app, "coverage-tab-meal-plan", self)
                if app.navigationBars.buttons.element(boundBy: 0).exists {
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                    Thread.sleep(forTimeInterval: 1.0)
                }
            } else {
                miss("coverage-tab-meal-plan", "the الجدول row is not in the meals menu")
            }
        } else {
            miss("coverage-tab-meal-plan", "the meals.more menu is not on الوجبات")
        }

        let add = app.buttons["meal.add"].firstMatch
        if add.waitForExistence(timeout: 20) {
            add.tap()
            if waitFor(app.buttons["meal.save"], 20) {
                snap(app, "coverage-tab-meal-new", self)
                if app.buttons["إلغاء"].exists { app.buttons["إلغاء"].tap() }
            } else {
                snap(app, "coverage-tab-meal-new-missing", self)
                miss("coverage-tab-meal-new", "the new-meal form did not open")
            }
        } else {
            miss("coverage-tab-meal-new", "the meal.add button is not on الوجبات")
        }
    }

    /// The four المزيد rows that never opened in the shots walk: الكشوف، حسابي، الشكاوى، الإعدادات.
    func test04_MoreRowsThatNeverOpened() throws {
        let rows: [(id: String, title: String, shot: String)] = [
            ("more.statements", "إرسال الكشوف", "coverage-more-statements"),
            ("more.account", "حسابي", "coverage-more-account"),
            ("more.complaints", "سجل الشكاوى", "coverage-more-complaints"),
            ("more.settings", "الإعدادات", "coverage-more-settings"),
        ]

        for row in rows {
            let app = demoApp()
            app.launch()
            guard waitFor(app.staticTexts["home.cash"], 60) else {
                XCTFail("الرئيسية did not render in demo mode")
                return
            }
            guard tapTab("المزيد", in: app), waitFor(app.navigationBars["المزيد"], 30) else {
                miss(row.shot, "المزيد did not open")
                app.terminate()
                continue
            }
            do {
                try app.openMoreRow(row.id, title: row.title)
            } catch {
                // the row's own centre, the same way the bar buttons are tapped: the system's
                // scroll-to-visible is what fails on this list
                let button = app.buttons[row.id].firstMatch
                if button.exists {
                    button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                    _ = app.navigationBars[row.title].waitForExistence(timeout: 20)
                }
            }
            if app.navigationBars[row.title].exists {
                Thread.sleep(forTimeInterval: 1.5)
                snap(app, row.shot, self)
            } else {
                snap(app, row.shot + "-missing", self)
                miss(row.shot, "\(row.id) did not open «\(row.title)»")
            }
            app.terminate()
        }
    }
}

// MARK: - the four write paths

final class WritePathTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    /// The demo's own meal, and a way to say whether it is on الوجبات right now.
    private let mealName = "غدا الضباط"

    private func mealOnScreen(_ app: XCUIApplication, timeout: TimeInterval = 15) -> Bool {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", mealName))
            .firstMatch.waitForExistence(timeout: timeout)
    }

    /// Long-press the meal card, then «احذف» in the menu, then «احذف» in the confirmation.
    @discardableResult
    private func deleteTheMeal(in app: XCUIApplication, _ test: XCTestCase) -> Bool {
        let card = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", mealName)).firstMatch
        guard card.waitForExistence(timeout: 30) else {
            miss("write-meal-card", "«\(mealName)» is not on الوجبات")
            return false
        }
        card.press(forDuration: 1.2)
        let menuDelete = app.buttons["احذف"].firstMatch
        guard menuDelete.waitForExistence(timeout: 10) else {
            miss("write-meal-menu", "the card's menu did not show «احذف»")
            return false
        }
        menuDelete.tap()
        let cancel = app.buttons["إلغاء"].firstMatch
        guard cancel.waitForExistence(timeout: 10) else {
            miss("write-meal-confirm", "no confirmation dialog after «احذف»")
            return false
        }
        app.buttons["احذف"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 2.0)
        return true
    }

    /// حذف وجبة: the meal leaves الوجبات, and the deletion is written down.
    func test01_DeletingAMealTakesItOffTheList() throws {
        let app = demoApp()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"], 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard tapTab("الوجبات", in: app) else {
            XCTFail("the الوجبات tab is not in the bar")
            return
        }
        _ = waitFor(app.staticTexts["meal.cost"], 40)
        guard mealOnScreen(app, timeout: 30) else {
            snap(app, "write-delete-before-missing", self)
            XCTFail("«\(mealName)» is not on الوجبات, so there is nothing to delete")
            return
        }
        snap(app, "write-delete-before", self)

        XCTAssertTrue(deleteTheMeal(in: app, self), "the delete flow could not be walked")
        snap(app, "write-delete-after", self)
        XCTAssertFalse(mealOnScreen(app, timeout: 5),
                       "the deleted meal is still on الوجبات")
    }

    /// تراجع: an operation المراقبة carried out is taken back from الرئيسية's own undo card.
    ///
    /// A meal delete leaves no undo entry at all: `UndoStack.push` is called only by `applyPlan`
    /// (AppModelMonitor.swift:18) and `reopenClosedMonth` (AppModelDoc.swift:29), and `writeDoc`
    /// (AppModelDoc.swift:7-15) snapshots nothing. So «تراجع عن آخر عملية» does not cover ordinary
    /// writes, and this walks the one path that does register one.
    func test02_UndoBringsBackTheMonitorsFix() throws {
        let app = demoApp()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"], 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard tapTab("المزيد", in: app) else {
            XCTFail("the المزيد tab is not in the bar")
            return
        }
        do {
            try app.openMoreRow("more.monitor", title: "المراقبة")
        } catch {
            XCTFail("المراقبة did not open")
            return
        }

        let fixes = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "monitor.fix."))
        guard fixes.count > 0 else {
            snap(app, "write-undo-no-fix", self)
            throw XCTSkip("المراقبة shows no fix to carry out, so there is nothing to undo")
        }
        snap(app, "write-undo-before", self)
        fixes.element(boundBy: 0).tap()
        let confirm = app.buttons["monitor.confirm"].firstMatch
        if confirm.waitForExistence(timeout: 10) { confirm.tap() }
        Thread.sleep(forTimeInterval: 2.5)

        guard tapTab("الرئيسية", in: app) else {
            XCTFail("the الرئيسية tab is not in the bar")
            return
        }
        let undo = app.buttons["home.undo"].firstMatch
        guard scrollTo(undo, in: app, tries: 8) else {
            snap(app, "write-undo-missing", self)
            XCTFail("الرئيسية shows no undo card after المراقبة carried out a fix")
            return
        }
        snap(app, "write-undo-card", self)
        undo.tap()
        let undoConfirm = app.buttons["تراجع"].firstMatch
        guard undoConfirm.waitForExistence(timeout: 10) else {
            snap(app, "write-undo-no-dialog", self)
            XCTFail("the undo card asked nothing before undoing")
            return
        }
        undoConfirm.tap()
        Thread.sleep(forTimeInterval: 2.5)
        snap(app, "write-undo-after", self)

        guard tapTab("المزيد", in: app) else { return }
        do {
            try app.openMoreRow("more.log", title: "السجل")
        } catch {
            XCTFail("السجل did not open after the undo")
            return
        }
        let taken = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "تراجع عن:")).firstMatch
        XCTAssertTrue(taken.waitForExistence(timeout: 20),
                      "the undo wrote nothing to السجل, so it may not have happened")
    }

    /// استرجاع من السلة: a deleted spend row comes back from the trash by its own «استرجاع».
    func test03_RestoringFromTheTrashBringsTheRowBack() throws {
        let app = demoApp()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"], 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard tapTab("المزيد", in: app) else {
            XCTFail("the المزيد tab is not in the bar")
            return
        }
        do {
            try app.openMoreRow("more.spend", title: "مصروف")
        } catch {
            XCTFail("مصروف did not open")
            return
        }
        let deletes = app.buttons.matching(identifier: "spend.delete")
        guard deletes.count > 0 else {
            snap(app, "write-trash-no-rows", self)
            XCTFail("مصروف shows no row to delete, so nothing can go to the trash")
            return
        }
        let before = deletes.count
        snap(app, "write-trash-before", self)
        deletes.element(boundBy: 0).tap()
        let confirm = app.buttons["امسح"].firstMatch
        guard confirm.waitForExistence(timeout: 10) else {
            XCTFail("the delete control asked nothing before taking the row out")
            return
        }
        confirm.tap()
        Thread.sleep(forTimeInterval: 2.5)
        snap(app, "write-trash-after", self)
        // why the row stays: the list may not have refreshed, or the write may have been refused
        print("SPEND-DELETE empty state: \(app.staticTexts["لسه مفيش مصاريف مسجلة."].exists), deletes: \(deletes.count)")
        let problems = app.staticTexts.matching(NSPredicate(
            format: "label CONTAINS %@ OR label CONTAINS %@", "فترة مقفولة", "مش مقروء"))
        print("SPEND-DELETE problem lines: \(problems.count)")
        for i in 0..<min(problems.count, 3) {
            print("SPEND-DELETE text: \(problems.element(boundBy: i).label)")
        }
        let gone = deletes.count
        XCTAssertEqual(gone, before - 1, "the row did not leave مصروف, so the trash cannot give it back")

        // home, then the trash tile
        guard tapTab("الرئيسية", in: app) else { return }
        _ = waitFor(app.staticTexts["home.cash"], 30)
        guard tapHomeTile("سلة المحذوفات", in: app) else {
            snap(app, "write-trash-tile-missing", self)
            XCTFail("the سلة المحذوفات tile could not be tapped")
            return
        }
        let restore = app.buttons["استرجاع"].firstMatch
        guard scrollTo(restore, in: app, tries: 6) else {
            snap(app, "write-trash-empty", self)
            XCTFail("the trash shows no «استرجاع», so the deleted row never reached it")
            return
        }
        snap(app, "write-trash-before-restore", self)
        restore.tap()
        Thread.sleep(forTimeInterval: 2.5)
        snap(app, "write-trash-after-restore", self)

        // back to مصروف: the row has to be there again
        if app.navigationBars.buttons.element(boundBy: 0).exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
            Thread.sleep(forTimeInterval: 1.0)
        }
        guard tapTab("المزيد", in: app) else { return }
        do {
            try app.openMoreRow("more.spend", title: "مصروف")
        } catch {
            XCTFail("مصروف did not open after the restore")
            return
        }
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(app.buttons.matching(identifier: "spend.delete").count, before,
                       "the restored row is not back on مصروف")
    }

    /// حفظ مرتين ورا بعض: two presses on النثريات' «حفظ» write one line to the log, not two.
    ///
    /// Run #42 read the money instead and proved nothing: the field on that screen is the remaining
    /// quantity, not an amount, so the consumed figure moved for a reason that had nothing to do
    /// with a double press. The log is the honest counter — every write appends one line
    /// («تحديث متبقي النثريات (N صنف)», MiscView.swift:215), and السجل prints those lines.
    func test04_TwoQuickSavesWriteOnce() throws {
        let app = demoApp()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"], 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        let written = NSPredicate(format: "label BEGINSWITH %@", "تحديث متبقي النثريات")

        guard tapTab("المزيد", in: app) else {
            XCTFail("the المزيد tab is not in the bar")
            return
        }
        do {
            try app.openMoreRow("more.log", title: "السجل")
        } catch {
            XCTFail("السجل did not open, so the baseline cannot be counted")
            return
        }
        Thread.sleep(forTimeInterval: 1.0)
        let before = app.staticTexts.matching(written).count
        snap(app, "write-twosaves-log-before", self)

        if app.navigationBars.buttons.element(boundBy: 0).exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
            Thread.sleep(forTimeInterval: 1.0)
        }
        do {
            try app.openMoreRow("more.misc", title: "النثريات")
        } catch {
            XCTFail("النثريات did not open")
            return
        }

        let field = app.textFields.matching(
            NSPredicate(format: "placeholderValue == %@", "فاضي = اتستهلك كله")).firstMatch
        guard field.waitForExistence(timeout: 20) else {
            snap(app, "write-twosaves-no-field", self)
            XCTFail("النثريات shows no incidentals field")
            return
        }
        field.tap()
        if !app.keyboards.element.waitForExistence(timeout: 5) {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = app.keyboards.element.waitForExistence(timeout: 5)
        }
        field.typeText("7")
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1.0)

        let save = app.buttons["حفظ"].firstMatch
        guard scrollTo(save, in: app, tries: 6) else {
            snap(app, "write-twosaves-no-save", self)
            XCTFail("«حفظ» never became tappable")
            return
        }
        save.tap()
        save.tap()
        Thread.sleep(forTimeInterval: 3.0)
        snap(app, "write-twosaves-after", self)

        if app.navigationBars.buttons.element(boundBy: 0).exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
            Thread.sleep(forTimeInterval: 1.0)
        }
        do {
            try app.openMoreRow("more.log", title: "السجل")
        } catch {
            XCTFail("السجل did not open after the saves, so the write cannot be counted")
            return
        }
        Thread.sleep(forTimeInterval: 1.5)
        let after = app.staticTexts.matching(written).count
        snap(app, "write-twosaves-log-after", self)
        print("TWOSAVES log lines before: \(before) | after: \(after)")
        XCTAssertEqual(after - before, 1,
                       "two presses on «حفظ» wrote \(after - before) lines to the log, not one")
    }
}
