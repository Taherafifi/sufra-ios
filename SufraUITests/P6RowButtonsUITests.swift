import XCTest

/// الأزرار اللي في صف واحد جوه List — كل واحد فيهم كان معرّض إن الصف يبلع دوسة.
///
/// The rule these guard: a row that holds more than one button must give each one its own tap
/// target. `.buttonStyle(.plain)` inside a list row does not, and a button that looks alive and
/// does nothing is worse than a button that is not there. Every case here presses the control and
/// checks the thing it was supposed to do, not that the control exists.
final class P6RowButtonsUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode")
            return app
        }
        return app
    }

    func testTrashPurgeTakesTheRowOut() throws {
        let app = try launch()
        // السلة مش صف في المزيد: زرار في الرئيسية (home.trash)
        let trash = app.buttons["home.trash"]
        guard trash.waitForExistence(timeout: 30) else {
            XCTFail("زرار سلة المحذوفات مش على الرئيسية"); return
        }
        trash.tap()

        let purge = app.buttons["trash.purge"].firstMatch
        guard purge.waitForExistence(timeout: 30) else {
            throw XCTSkip("السلة فاضية في الديمو، فمفيش صف يتمسح نهائي")
        }
        let before = app.buttons.matching(identifier: "trash.purge").count
        XCTAssertTrue(purge.isHittable, "«حذف نهائي» ظاهر ومش بيتلمس")
        purge.tap()

        let confirm = app.buttons["امسح"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "«حذف نهائي» ماسألش الأول")
        confirm.tap()

        let fewer = expectation(for: NSPredicate(format: "count == %d", before - 1),
                                evaluatedWith: app.buttons.matching(identifier: "trash.purge"))
        wait(for: [fewer], timeout: 30)
        XCTAssertEqual(app.buttons.matching(identifier: "trash.purge").count, before - 1,
                       "«حذف نهائي» اتداس والصف فضل")
    }

    func testSupplierSettleOpensTheSheet() throws {
        let app = try launch()
        guard app.tapTab("المزيد") else { XCTFail("المزيد tab never appeared"); return }
        try app.openMoreRow("more.suppliers", title: "الموردين والعهد")

        let settle = app.buttons["سداد"].firstMatch
        guard settle.waitForExistence(timeout: 30) else {
            throw XCTSkip("مفيش مورد عليه متبقي في الديمو")
        }
        settle.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 15),
                      "«سداد» اتداس وشيت السداد مافتحش")
    }
}
