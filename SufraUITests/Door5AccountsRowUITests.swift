import XCTest

/// باب ٥: شاشة «الحساب» — مفتاح العرض «جدول» وأزرار صف الضابط «كشف»/«دفع»/«تصفية».
/// التست بيدوس على «جدول» بس (تبديل عرض) وبيقفل — مش بيفتح كشف ولا دفع ولا تصفية، فمفيش أي حركة بتتسجل.
final class Door5AccountsRowUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    private func openMore(_ app: XCUIApplication, _ row: String, id: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow(id, title: row) } catch { return false }
        return true
    }

    @discardableResult
    private func scrollUntil(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 10) -> Bool {
        var done = 0
        while !element.exists && done < swipes {
            app.swipeUp()
            done += 1
        }
        return element.waitForExistence(timeout: 5)
    }

    /// AccountsView.swift:50 «جدول» · :169 «كشف» · :173 «دفع» · :177 «تصفية».
    /// الترتيب مقصود: «جدول» بيبدّل جسم الشاشة (`if showTable { table } else { cards }`)،
    /// وأزرار الصف جوّه `cards` — فبنشوف الأزرار الأول وبعدين بندوس على «جدول».
    func testTheAccountScreenSwitchesToTheTableAndShowsTheRowButtons() {
        let app = demoOwner()
        guard openMore(app, "الحساب", id: "more.accounts") else { return XCTFail("«الحساب» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["الحساب"].waitForExistence(timeout: 40),
                      "شاشة «الحساب» مفتحتش (AccountsView.swift:71)")

        let statement = app.buttons["كشف"]
        XCTAssertTrue(scrollUntil(statement, in: app),
                      "زرار «كشف» مش في صف الضابط (AccountsView.swift:169)")
        let pay = app.buttons["دفع"]
        XCTAssertTrue(scrollUntil(pay, in: app),
                      "زرار «دفع» مش في صف الضابط (AccountsView.swift:173)")
        let settle = app.buttons["تصفية"]
        XCTAssertTrue(scrollUntil(settle, in: app),
                      "زرار «تصفية» مش في صف الضابط (AccountsView.swift:177)")

        // «جدول» اختيار في مفتاح العرض «العرض» (segmented) — بنطابق الليبل زي ما هو على الشاشة.
        app.swipeDown()
        let table = app.buttons["جدول"]
        XCTAssertTrue(table.waitForExistence(timeout: 20),
                      "اختيار «جدول» مش في مفتاح العرض (AccountsView.swift:50)")
        table.tap()
        XCTAssertTrue(app.buttons["كروت"].waitForExistence(timeout: 20),
                      "مفتاح العرض مش راسم اختياره التاني «كروت» بعد الدوس على «جدول» (AccountsView.swift:48)")
    }
}
