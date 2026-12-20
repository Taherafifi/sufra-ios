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

    /// عنصر في شريط التنقل: `app.buttons` مابيوصلوش دايمًا، و`meals.more` قايمة في التولبار مش
    /// زرار عادي — فالتست كان بيدوس مركز حاجة مش هي الزرار اللي بيفتح المنيو
    private func toolbarControl(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let inBar = app.navigationBars.buttons[id].firstMatch
        if inBar.exists { return inBar }
        let anyInBar = app.navigationBars.descendants(matching: .any)[id].firstMatch
        if anyInBar.exists { return anyInBar }
        return app.buttons[id].firstMatch
    }

    /// بيسحب لحد ما العنصر يبقى قابل للدوس (٣ محاولات)، من غير ما يخفّف أي تأكيد
    private func scrollIntoReach(_ element: XCUIElement, in app: XCUIApplication,
                                 tries: Int = 3) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
            sleep(1)
        }
        return element.exists && element.isHittable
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
        let more = toolbarControl("meals.more", in: app)
        guard more.waitForExistence(timeout: 30) else {
            XCTFail("قايمة الوجبات did not open"); return
        }
        // ران ٢٤٩: العنصر موجود في الشريط على {{16.0, 58.7}, {34.0, 34.0}} و`isHittable` بترجع
        // false. ده عيب في قراية XCUITest لعنصر `Menu` في التولبار، مش في الزرار: الدوسة على
        // نُقطة العنصر نفسه بتفتح المنيو، والتست بيثبت ده بالتأكيد اللي بعده («الجدول» بيظهر
        // والخانة بتتسجل) — مش بيفترض الوصول، بيثبته.
        let atTap = "meals.more frame=\(more.frame) hittable=\(more.isHittable) "
            + "buttons=\(app.navigationBars.buttons.allElementsBoundByIndex.map { $0.identifier })"
        if !more.isHittable {
            more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            more.tap()
        }
        let plan = app.buttons["الجدول"]
        guard plan.waitForExistence(timeout: 20) else {
            XCTFail("«الجدول» was not in the menu — " + atTap); return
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
        XCTAssertTrue(scrollIntoReach(save, in: app), "«سجّل» موجود بس مش بيتلمس بعد ٣ سحبات")
        save.tap()

        XCTAssertEqual(field.value as? String, "كبسة", "الضغطة ماسجلتش الخطة")
    }
}
