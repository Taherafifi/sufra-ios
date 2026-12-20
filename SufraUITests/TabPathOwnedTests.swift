import XCTest

/// تاب بيملك مساره (قرار طاهر): الدوسة على التاب وهو مفتوح بترجّع مسار التاب لأوله، والشاشة
/// الجذر مابتتبنيش من أولها. الرئيسية والمزيد كانوا كده من الأول؛ ده بيغطي التلاتة الباقيين:
/// المشتريات والوجبات والمخزن.
final class TabPathOwnedTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func demoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    /// عنصر في شريط التنقل: `app.buttons` مابيوصلوش دايمًا، والقوايم في التولبار مش زرار عادي.
    private func toolbarControl(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let inBar = app.navigationBars.buttons[id].firstMatch
        if inBar.exists { return inBar }
        let anyInBar = app.navigationBars.descendants(matching: .any)[id].firstMatch
        if anyInBar.exists { return anyInBar }
        return app.buttons[id].firstMatch
    }

    private func openTab(_ app: XCUIApplication, tab: String, root: String) {
        XCTAssertTrue(app.tapTab(tab), "تاب \(tab) ماظهرش في الشريط")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: root).firstMatch
                        .waitForExistence(timeout: 30),
                      "\(tab) مافتحتش")
    }

    /// الوجبات: «الجدول» بتتفتح على مسار التاب، والدوسة التانية على تاب الوجبات بترجّعها.
    func testTheMealsTabOwnsItsPath() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        openTab(app, tab: "الوجبات", root: "meal.root")

        let more = toolbarControl("meals.more", in: app)
        guard more.waitForExistence(timeout: 30) else {
            XCTFail("قايمة الوجبات مش في شريط التنقل"); return
        }
        app.tapFixed(more)
        let plan = app.buttons["الجدول"].firstMatch
        guard plan.waitForExistence(timeout: 20) else {
            XCTFail("«الجدول» مش في القايمة"); return
        }
        plan.tap()

        let slot = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@",
                                                       "plan.text.")).firstMatch
        guard slot.waitForExistence(timeout: 30) else {
            XCTFail("خطة الوجبات مافتحتش من «الجدول»"); return
        }

        XCTAssertTrue(app.tapTab("الوجبات"), "تاب الوجبات مالقاش نفسه")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "meal.root").firstMatch
                        .waitForExistence(timeout: 20),
                      "الدوسة التانية على تاب الوجبات مارجّعتوش لجذره")
        XCTAssertFalse(slot.exists, "خطة الوجبات فضلت مفتوحة بعد الدوس على التاب")
    }

    /// المخزن: «جرد موجّه» بيتزق على مسار التاب من الزرار، والدوسة التانية بترجّعه.
    func testTheStockTabOwnsItsPath() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        openTab(app, tab: "المخزون", root: "inventory.root")

        let stocktake = app.buttons["inventory.stocktake"].firstMatch
        guard stocktake.waitForExistence(timeout: 30) else {
            XCTFail("زرار «جرد موجّه» مش على المخزون"); return
        }
        app.tapFixed(stocktake)
        let count = app.textFields["stocktake.count"].firstMatch
        guard count.waitForExistence(timeout: 30) else {
            XCTFail("الجرد الموجّه مافتحش من الزرار"); return
        }

        XCTAssertTrue(app.tapTab("المخزون"), "تاب المخزون مالقاش نفسه")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "inventory.root").firstMatch
                        .waitForExistence(timeout: 20),
                      "الدوسة التانية على تاب المخزون مارجّعتوش لجذره")
        XCTAssertFalse(count.exists, "الجرد الموجّه فضل مفتوح بعد الدوس على التاب")
    }

    /// المشتريات: مفيش شاشة مفتوحة على المسار النهاردة، فالدوسة التانية مابتعملش حاجة — والحارس
    /// إن الشاشة مابتتبنيش من أولها: اللي مكتوب في البحث بيفضل مكانه.
    func testThePurchasesTabKeepsItsRootAlive() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        openTab(app, tab: "المشتريات", root: "buy.root")

        let search = app.textFields["buy.search"].firstMatch
        guard search.waitForExistence(timeout: 30) else {
            XCTFail("خانة البحث مش على المشتريات"); return
        }
        app.tapFixed(search)
        search.typeText("12")
        XCTAssertEqual(search.value as? String, "12", "الكتابة في خانة البحث مادخلتش")

        XCTAssertTrue(app.tapTab("المشتريات"), "تاب المشتريات مالقاش نفسه")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "buy.root").firstMatch
                        .waitForExistence(timeout: 20),
                      "المشتريات مالقاش جذره بعد الدوس على التاب")
        XCTAssertEqual(search.value as? String, "12",
                       "الدوس على تاب المشتريات بنى الشاشة من أولها: البحث فضى")
    }
}
