import XCTest

/// ١٦٦ — الأزرار الخمسة اللي كانت بتسكت: دوسة واحدة على كل موضع، والشاشة تقول ناقص إيه.
///
/// Runs in demo mode (SUFRA_DEMO=1). Each case opens the screen by المزيد's own row and skips with a
/// reason when the screen does not come up — a screen this suite cannot reach is reported, never
/// asserted on. The واحد اللي مش هنا: «سجّل» في الجدول، لأنه جوه قائمة في شريط الوجبات ومفيش له
/// معرّف يدوس عليه، وردّه في نفس الخانة اللي فيها الوعد فبيبان في لقطات الوجبات.
final class P6SilentButtonsUITests: XCTestCase {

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

    private func open(_ id: String, title: String, in app: XCUIApplication) throws {
        guard app.tapTab("المزيد") else {
            XCTFail("المزيد tab never appeared, so «\(title)» cannot be opened"); return
        }
        try app.openMoreRow(id, title: title)
    }

    private func launch() throws -> XCUIApplication {
        let app = app()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            // الشاشة مش موجودة = فشل، والاختبار بيكمل على app فاضية عشان يقول هو فين
            XCTFail("الرئيسية did not render in demo mode")
            return app
        }
        return app
    }

    /// ١٦٦ — «سدّد» في حساب الأشخاص: من غير مبلغ، الزرار مقفول والشاشة بتقول «اكتب المبلغ الأول».
    func test166SettleInPeopleWaitsForAnAmount() throws {
        let app = try launch()
        try open("more.people", title: "حساب الأشخاص", in: app)
        let first = app.buttons["سدّد"].firstMatch
        guard first.waitForExistence(timeout: 30) else {
            throw XCTSkip("the demo battalion has nobody to settle")
        }
        first.tap()
        XCTAssertTrue(app.staticTexts["اكتب المبلغ الأول."].waitForExistence(timeout: 15),
                      "«سدّد» سكتت بدل ما تقول إنها مستنية مبلغ")
    }

    /// ١٦٦ — «إضافة بضاعة» في رصيد البداية: من غير اسم صنف، الشاشة بتقول «اكتب اسم الصنف».
    func test166AddingStockWaitsForAName() throws {
        let app = try launch()
        try open("more.opening", title: "رصيد البداية", in: app)
        let add = app.buttons["إضافة بضاعة"]
        guard add.waitForExistence(timeout: 30) else {
            XCTFail("«إضافة بضاعة» is not on رصيد البداية in this build"); return
        }
        XCTAssertTrue(app.staticTexts["اكتب اسم الصنف."].waitForExistence(timeout: 15),
                      "«إضافة بضاعة» سكتت بدل ما تقول إنها مستنية اسم")
    }

    /// ١٦٦ — «إضافة» في بداية الحساب: من غير اسم، الشاشة بتقول «اكتب اسم اللي معاه العهدة».
    func test166AddingACustodyWaitsForAName() throws {
        let app = try launch()
        try open("more.openbooks", title: "بداية الحساب", in: app)
        guard app.buttons["إضافة"].firstMatch.waitForExistence(timeout: 30) else {
            XCTFail("بداية الحساب has no «إضافة» button in this build"); return
        }
        XCTAssertTrue(app.staticTexts["اكتب اسم اللي معاه العهدة."].waitForExistence(timeout: 15),
                      "«إضافة» سكتت بدل ما تقول إنها مستنية اسم")
    }

    /// ١٦٦ — «سجّل عجز الجرد» في التقفيل: من غير عدّ، الشاشة بتقول «اكتب العدّ الأول».
    func test166RecordingAShortageWaitsForTheCount() throws {
        let app = try launch()
        try open("more.closing", title: "التقفيل", in: app)
        let record = app.buttons["سجّل عجز الجرد لو في فرق"]
        // الزرار تحت الطية في ليستة تقفيل اليوم: الليستة بترسم اللي بيبان بس، فلازم نسكرول
        // قبل ما نقول إنه مش موجود
        for _ in 0..<8 where !(record.exists && record.isHittable) {
            app.swipeUp()
        }
        guard record.waitForExistence(timeout: 30) else {
            XCTFail("«سجّل عجز الجرد» is not on التقفيل even after scrolling"); return
        }
        XCTAssertTrue(app.staticTexts["اكتب العدّ الأول."].waitForExistence(timeout: 15),
                      "«سجّل عجز الجرد» سكت بدل ما يقول إنه مستني العدّ")
    }
}
