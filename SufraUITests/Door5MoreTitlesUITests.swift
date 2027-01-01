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

    /// HandoversView.swift:171 عنوان «التسليم» · :87 «التاريخ» — الشاشة دي صفها `more.handovers`.
    func testTheHandoversScreenShowsItsTitleAndDate() {
        let app = demoOwner()
        guard openMore(app, "التسليم", id: "more.handovers") else { return XCTFail("«التسليم» مش في المزيد") }
        let door5_464 = app.navigationBars["التسليم"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "HandoversView.swift", line: 171, text: "التسليم", ok: door5_464)
        XCTAssertTrue(door5_464,
        "عنوان «التسليم» مش على الشاشة (HandoversView.swift:171)")
        let door5_460 = app.staticTexts["التاريخ"].waitForExistence(timeout: 20)
        Door5ItemPrinter.line(file: "HandoversView.swift", line: 87, text: "التاريخ", ok: door5_460)
        XCTAssertTrue(door5_460,
        "«التاريخ» مش في شاشة التسليم (HandoversView.swift:87)")
    }

    /// HandoversView.swift:337 قسم «السجل» — السطر ده جوّه `CustodyHandoverView` في نفس الملف
    /// (شاشة «تسليم ميس»، صف `more.custodyhandover`)، مش شاشة «التسليم» اللي فوقها في الملف.
    func testTheCustodyHandoverScreenShowsItsLog() {
        let app = demoOwner()
        guard openMore(app, "تسليم ميس", id: "more.custodyhandover")
        else { return XCTFail("«تسليم ميس» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["تسليم ميس"].waitForExistence(timeout: 40),
                      "شاشة «تسليم ميس» مفتحتش (HandoversView.swift:360)")
        let door5_881 = scrollUntil(app.staticTexts["السجل"], in: app)
        Door5ItemPrinter.line(file: "HandoversView.swift", line: 337, text: "السجل", ok: door5_881)
        XCTAssertTrue(door5_881,
        "قسم «السجل» مش في شاشة تسليم ميس (HandoversView.swift:337)")
    }

    /// SuppliersView.swift:467 عنوان «الموردين والعهد».
    func testTheSuppliersScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "الموردين والعهد", id: "more.suppliers")
        else { return XCTFail("«الموردين والعهد» مش في المزيد") }
        let door5_142 = app.navigationBars["الموردين والعهد"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "SuppliersView.swift", line: 467, text: "الموردين والعهد", ok: door5_142)
        XCTAssertTrue(door5_142,
        "عنوان «الموردين والعهد» مش على الشاشة (SuppliersView.swift:467)")
    }

    /// MonitorView.swift:215 عنوان «المراقبة».
    func testTheMonitorScreenTitle() {
        let app = demoOwner()
        guard openMore(app, "المراقبة", id: "more.monitor") else { return XCTFail("«المراقبة» مش في المزيد") }
        let door5_530 = app.navigationBars["المراقبة"].waitForExistence(timeout: 40)
        Door5ItemPrinter.line(file: "MonitorView.swift", line: 215, text: "المراقبة", ok: door5_530)
        XCTAssertTrue(door5_530,
        "عنوان «المراقبة» مش على الشاشة (MonitorView.swift:215)")
    }
}
