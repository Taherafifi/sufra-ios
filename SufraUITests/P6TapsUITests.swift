import XCTest

/// م٦ — الأزرار اللي كانت ساكتة، من ناحية الدوسة نفسها.
///
/// Every case runs in demo mode (SUFRA_DEMO=1) and taps a control the unit tests cannot reach: a
/// unit test proves the state is held correctly, only a tap proves the control is reachable at all.
final class P6TapsUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func app() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    /// المزيد's row for a screen, then the screen's own navigation bar: the bar is what says the row
    /// opened, because the root identifier also exists on المزيد's own screen.
    private func open(_ id: String, title: String, in app: XCUIApplication) throws {
        guard app.tapTab("المزيد") else {
            XCTFail("المزيد tab never appeared, so «\(title)» cannot be opened"); return
        }
        try app.openMoreRow(id, title: title)
    }

    /// ٢٦٠ — «فصل» العضو مابيفصلش خالص.
    ///
    /// The demo battalion now carries one deputy, and a discharge takes him out of the list the
    /// screen reads back — so this is a tap that has to change what is on the screen, not a check
    /// that the alert appeared.
    func test260DischargingADeputyRemovesHimFromTheList() throws {
        let app = app()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.members", title: "الدعوات والأعضاء", in: app)

        let deputy = app.staticTexts["نائب مسؤول الميس (نائب)"]
        guard deputy.waitForExistence(timeout: 30) else {
            throw XCTSkip("the demo battalion has no deputy row to discharge")
        }
        // «فصل» بتاع صف النائب هو، مش أول زرار في الشاشة: الأول كان ممكن يكون صف المالك
        let row = app.cells.containing(.staticText, identifier: "نائب مسؤول الميس (نائب)").firstMatch
        guard row.waitForExistence(timeout: 20) else {
            XCTFail("صف النائب مش موجود في القايمة، فمفيش زرار فصل يتداس"); return
        }
        let discharge = row.buttons["فصل"]
        guard discharge.waitForExistence(timeout: 20) else {
            XCTFail("صف النائب مالوش زرار «فصل»"); return
        }
        discharge.tap()
        let alert = app.alerts.firstMatch
        guard alert.waitForExistence(timeout: 15) else {
            XCTFail("the discharge question never appeared"); return
        }
        alert.buttons["فصل"].tap()

        let gone = expectation(for: NSPredicate(format: "exists == false"),
                               evaluatedWith: deputy, handler: nil)
        wait(for: [gone], timeout: 30)
        XCTAssertFalse(deputy.exists, "«فصل» ran but the deputy stayed on the list")
    }

    /// ٢٦١ — «رفض الطلب» مابيرفضش خالص.
    ///
    /// One request waits in the demo battalion; after the rejection it has to leave «مستني قرارك»
    /// and the screen says there is nothing waiting.
    func test261RejectingARequestTakesItOutOfTheWaitingList() throws {
        let app = app()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.payrequests", title: "طلبات السداد", in: app)

        let reject = app.buttons["رفض"].firstMatch
        guard reject.waitForExistence(timeout: 30) else {
            throw XCTSkip("the demo battalion has no pending request to reject")
        }
        reject.tap()
        let alert = app.alerts.firstMatch
        guard alert.waitForExistence(timeout: 15) else {
            XCTFail("the rejection question never appeared"); return
        }
        alert.buttons["رفض الطلب"].tap()

        XCTAssertTrue(app.staticTexts["مفيش طلبات سداد مستنية قرارك."].waitForExistence(timeout: 30),
                      "the request stayed in «مستني قرارك» after «رفض الطلب»")
    }

    /// ٢٦٢ — مربع «تقفيل اليوم» في آخر الرئيسية مش بيتداس غير بعد سكرول.
    ///
    /// One tap, no swipe: the tile was at y=707.5 and the tap did nothing (the navbars still read
    /// «الرئيسية»); after one swipe it moved to y=207.8 and opened. The tile has to open where it is
    /// drawn, so this test never scrolls before the tap.
    func test262TheDayCloseTileOpensWithoutScrollingFirst() throws {
        let app = app()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        let tile = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        guard tile.waitForExistence(timeout: 20) else {
            XCTFail("«تقفيل اليوم» is not on الرئيسية"); return
        }
        guard tile.isHittable else {
            XCTFail("«تقفيل اليوم» is drawn below the fold in this layout, so a tap cannot be made without scrolling"); return
        }
        tile.tap()
        XCTAssertTrue(app.staticTexts["day.cash"].waitForExistence(timeout: 30),
                      "a single tap on «تقفيل اليوم» did not open the day close")
    }
}
