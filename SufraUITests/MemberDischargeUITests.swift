import XCTest

/// بند ٢٦٠ — زرار «فصل» في «الدعوات والأعضاء»: كان ظاهر وبيتلمس والتنبيه مابيطلعش، ولما التنبيه
/// طلع القرار كان بيروح على حالة فاضية لأن الـalert بيفضّي الحالة قبل الهاندلر.
///
/// التست ده بيدوس الزرار الحقيقي في صف النائب في الديمو، ويأكد التنبيه، ويتأكد إن الصف خرج من
/// القايمة. «ظاهر» مش إثبات — الأثر هو الإثبات.
final class MemberDischargeUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testDischargingTheDemoDeputyTakesHisRowOut() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")
        guard app.tapTab("المزيد") else { XCTFail("المزيد tab never appeared"); return }
        try app.openMoreRow("more.members", title: "الدعوات والأعضاء")

        // النائب في ديمو الكتيبة: `demo-deputy` (DemoData.memberRows)
        let remove = app.buttons["member.remove.demo-deputy"]
        guard remove.waitForExistence(timeout: 30) else {
            XCTFail("زرار «فصل» مش على صف النائب — أو النائب مش في القايمة أصلًا")
            return
        }
        XCTAssertTrue(remove.isHittable, "«فصل» ظاهر ومش بيتلمس")
        remove.tap()

        // التنبيه بيسأل الأول، والزرار اللي جواه هو اللي بيفصل
        let confirm = app.alerts.buttons["فصل"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 15), "«فصل» ماسألش الأول")
        confirm.tap()

        XCTAssertTrue(remove.waitForNonExistence(timeout: 30),
                      "«فصل» اتداس والصف فضل في القايمة")
        let done = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "تم فصل")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 20), "الصف خرج من غير جملة تقول إنه اتفصل")
    }
}
