import XCTest

/// باب ٥: عناوين شاشات المزيد اللي كانت «غير مغطى» في سجل الـ١١٨٥ + أول بندين في شاشة التسليم.
/// العنوان بيتقاس على `navigationBars` بتاع الشاشة نفسها، والفتح بالهيلبر الرسمي `openMoreRow`.
final class Door5MoreTitlesUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// بيفتح شاشة من صف في المزيد بالهيلبر الرسمي — مش بدوسة على أول نص مطابق.
    private func openMore(_ app: XCUIApplication, _ row: String, id: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow(id, title: row) } catch { return false }
        return true
    }

    /// شاشة التسليم طويلة (بطاقة + بيكر + ٤ حقول + زرار قبل قسم «السجل»)، فالسحب على
    /// الـcollectionView بتاع القائمة نفسه وبسقف أعلى — ٨ سحبات على `app` مكانوش كافيين في #609.
    @discardableResult
    private func scrollUntil(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 20) -> Bool {
        var done = 0
        while !element.exists && done < swipes {
            let list = app.collectionViews.firstMatch
            if list.exists { list.swipeUp() } else { app.swipeUp() }
            done += 1
        }
        return element.waitForExistence(timeout: 5)
    }

    /// HandoversView.swift:171 عنوان «التسليم» · :87 «التاريخ» · :337 قسم «السجل».
    func testTheHandoversScreenShowsItsTitleDateAndLog() {
        let app = demoOwner()
        guard openMore(app, "التسليم", id: "more.handovers") else { return XCTFail("«التسليم» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["التسليم"].waitForExistence(timeout: 40),
                      "عنوان «التسليم» مش على الشاشة (HandoversView.swift:171)")
        XCTAssertTrue(app.staticTexts["التاريخ"].waitForExistence(timeout: 20),
                      "«التاريخ» مش في شاشة التسليم (HandoversView.swift:87)")
        let log = app.staticTexts["السجل"]
        XCTAssertTrue(scrollUntil(log, in: app),
                      "قسم «السجل» مش في شاشة التسليم (HandoversView.swift:337)")
    }

    /// SuppliersView.swift:467 عنوان «الموردين والعهد».
    func testTheSuppliersScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الموردين والعهد", id: "more.suppliers")
        else { return XCTFail("«الموردين والعهد» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["الموردين والعهد"].waitForExistence(timeout: 40),
                      "عنوان «الموردين والعهد» مش على الشاشة (SuppliersView.swift:467)")
    }

    /// MonitorView.swift:215 عنوان «المراقبة».
    func testTheMonitorScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "المراقبة", id: "more.monitor") else { return XCTFail("«المراقبة» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["المراقبة"].waitForExistence(timeout: 40),
                      "عنوان «المراقبة» مش على الشاشة (MonitorView.swift:215)")
    }
}
