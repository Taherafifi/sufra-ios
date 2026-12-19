import XCTest

/// ١٦٦ — «سجّل» في خطة الوجبات، من ناحية الدوسة.
///
/// The unit tests prove the reply is shared (`ActionReply`); only a tap proves the button in the
/// meals list is reachable and that pressing it writes the slot. The button carries the slot in its
/// identifier, so the test never depends on which week the screen happens to open on.
final class P6PlanSaveTapUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func test166SavingAPlanSlotSticks() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        guard app.tapTab("الوجبات") else {
            XCTFail("الوجبات tab never appeared"); return
        }
        let more = app.buttons["meals.more"]
        guard more.waitForExistence(timeout: 30) else {
            XCTFail("قايمة الوجبات did not open"); return
        }
        more.tap()
        let plan = app.buttons["الجدول"]
        guard plan.waitForExistence(timeout: 20) else {
            XCTFail("«الجدول» was not in the menu"); return
        }
        plan.tap()

        // the first slot the screen draws: its field and its own «سجّل»
        let field = app.textFields.matching(NSPredicate(format: "identifier BEGINSWITH %@", "plan.text.")).firstMatch
        guard field.waitForExistence(timeout: 30) else {
            XCTFail("خطة الوجبات did not draw a slot"); return
        }
        let slot = field.identifier.replacingOccurrences(of: "plan.text.", with: "")
        field.tap()
        field.typeText("كبسة")

        let save = app.buttons["plan.save." + slot]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "«سجّل» مش موجود في الخانة")
        XCTAssertTrue(save.isHittable, "«سجّل» موجود بس مش بيتلمس")
        save.tap()

        XCTAssertEqual(field.value as? String, "كبسة", "الضغطة ماسجلتش الخطة")
    }
}
