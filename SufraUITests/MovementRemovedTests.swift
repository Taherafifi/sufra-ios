import XCTest

/// حركة جديدة اتشالت بقرار المالك (١٨ ديسمبر): المزيد مابقاش فيه صف بيوصلها.
///
/// الصف كان بيحمل `more.movement` وبيوصل شاشة قيود بطرفين محدش بيكتب فيها. الشاشة والمسار
/// اتشالوا، والتست ده بيمسك أي رجوع ليهم: بيدوّر على الصف في القايمة كلها، مش في أول شاشة بس،
/// لأن المزيد طويلة والصف كان في نصها.
final class MovementRemovedTests: XCTestCase {

    func testTheMoreListHasNoMovementRow() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 60),
                      "الرئيسية did not render")

        guard app.tapTab("المزيد") else {
            return XCTFail("the المزيد tab is not in the tab bar")
        }
        XCTAssertTrue(app.navigationBars["المزيد"].waitForExistence(timeout: 30),
                      "المزيد did not open")

        var found: String?
        for _ in 0..<14 {
            if app.buttons["more.movement"].exists {
                found = "more.movement"
                break
            }
            if app.staticTexts["حركة جديدة"].exists {
                found = "«حركة جديدة»"
                break
            }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }

        XCTAssertNil(found, "المزيد لسه فيه \(found ?? "") — الشاشة دي اتشالت")
    }
}
