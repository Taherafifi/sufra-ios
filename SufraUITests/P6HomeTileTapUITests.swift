import XCTest

/// ٢٥٩ — الشريط العايم بيغطي نص الصف اللي تحته في الرئيسية.
///
/// The evidence from run 46: «تقفيل اليوم» sat at y=707.5 and a tap did nothing, then after one
/// swipeUp it moved to y=207.8 and opened. The fix for ٢٦٢ took the LazyVGrid out of the list row
/// (a lazy grid inside one row only hit-tests the part it laid out last), which is the same
/// mechanism this item describes. This is the item's own acceptance test, so the next run says
/// whether the tile opens with one tap and no scroll.
final class P6HomeTileTapUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test259TheDayCloseTileOpensWithOneTapAndNoScroll() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        let tile = app.buttons["home.dayclose"]
        guard tile.waitForExistence(timeout: 30) else {
            XCTFail("«تقفيل اليوم» was not on the screen"); return
        }
        // what the run prints before it fails, so a red run says where the tile was instead of
        // sending us back to investigate: hittable, frame, and where the bar starts
        let bar = app.buttons["الرئيسية"].firstMatch
        let line = "home.dayclose hittable=\(tile.isHittable) frame=\(tile.frame) "
            + "homeTabFrame=\(bar.exists ? "\(bar.frame)" : "none") window=\(app.windows.firstMatch.frame)"
        print("٢٥٩ evidence: " + line)
        XCTAssertTrue(tile.isHittable, "المربع ظاهر بس مش بيتلمس من غير سكرول — " + line)
        tile.tap()

        // the day's own cash line: proof the screen behind the tap opened, not just that a tap landed
        XCTAssertTrue(app.staticTexts["day.cash"].waitForExistence(timeout: 20),
                      "دوسة واحدة من غير سكرول مافتحتش شاشة تقفيل اليوم — " + line)
    }
}
