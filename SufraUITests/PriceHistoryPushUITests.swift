import XCTest

/// خطر ١ من #i3ha1g: «تاريخ الأسعار» من الرئيسية كان بياخد نسخة الشيت، اللي معاها
/// `NavigationStack` بتاعها. الدفع اللي جوّه ستاك تاني بيطلّع شاشة من غير زرار رجوع.
///
/// الدليل اللي التست بيقيسه: بعد الدوسة، الشاشة بتفتح ومعاها زرار رجوع للرئيسية. لو النسخة
/// القديمة رجعت، الشاشة بتفتح من غير زرار رجوع (أو بزرار «تم» بتاع الشيت)، والتست يفشل.
final class PriceHistoryPushUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTheHomeTilePushesTheListWithABackButton() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        // الرئيسية ليستة كسولة: الصف اللي تحت الشاشة مش موجود في شجرة الوصول أصلًا، فالسحب جزء
        // من البحث مش تصحيح للناتج — التست كان بيسأل عن صف مالوش وجود قبل ما يسحب
        let tile = app.buttons["تاريخ الأسعار"].firstMatch
        for _ in 0..<5 where !tile.exists {
            app.swipeUp()
            sleep(1)
        }
        guard tile.waitForExistence(timeout: 30) else {
            XCTFail("«تاريخ الأسعار» was not on الرئيسية بعد السحب"); return
        }
        if !tile.isHittable { tile.swipeUp() }
        let line = "price history tile hittable=\(tile.isHittable) frame=\(tile.frame) "
            + "window=\(app.windows.firstMatch.frame)"
        print("خطر ١ evidence: " + line)
        tile.tap()

        // the screen's own title, so we know the push landed on the list and not on nothing
        XCTAssertTrue(app.navigationBars["تاريخ الأسعار"].waitForExistence(timeout: 20),
                      "«تاريخ الأسعار» did not open from الرئيسية — " + line)

        // the trap itself: a nested stack has no back button, a push does
        let back = app.navigationBars["تاريخ الأسعار"].buttons.firstMatch
        XCTAssertTrue(back.exists,
                      "الشاشة اتفتحت من غير زرار رجوع — يعني اتدفعت وهي شايلة NavigationStack بتاعها — " + line)
        back.tap()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 20),
                      "زرار الرجوع مارجّعناش للرئيسية — " + line)
    }
}
