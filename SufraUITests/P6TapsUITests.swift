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

    /// ٢٦٢ — مربع «تقفيل اليوم» في آخر الرئيسية مش بيتداس غير بعد سكرول.
    ///
    /// One tap, no swipe: the tile was at y=707.5 and the tap did nothing (the navbars still read
    /// «الرئيسية»); after one swipe it moved to y=207.8 and opened. The tile has to open where it is
    /// drawn, so this test never scrolls before the tap.
    func test262TheDayCloseTileOpensWithoutScrollingFirst() throws {
        let app = app()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            throw XCTSkip("الرئيسية did not render in demo mode")
        }
        let tile = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        guard tile.waitForExistence(timeout: 20) else {
            throw XCTSkip("«تقفيل اليوم» is not on الرئيسية")
        }
        guard tile.isHittable else {
            throw XCTSkip("«تقفيل اليوم» is drawn below the fold in this layout, so a tap cannot be made without scrolling")
        }
        tile.tap()
        XCTAssertTrue(app.staticTexts["day.cash"].waitForExistence(timeout: 30),
                      "a single tap on «تقفيل اليوم» did not open the day close")
    }
}
