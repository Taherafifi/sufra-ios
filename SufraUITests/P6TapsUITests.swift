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

        // الصف بيتعرف بمعرّفه مش باسمه: اسم صف الديمو اتغيّر قبل كده، والتست كان بيعدّي بالـskip
        // وهو فاكر إن مفيش نائب أصلًا
        let discharge = app.buttons["member.remove.demo-deputy"].firstMatch
        guard discharge.waitForExistence(timeout: 30) else {
            XCTFail("صف النائب في الديمو مالوش زرار «فصل» — الديمو لازم يفضل فيه نائب يتفصل")
            return
        }
        XCTAssertTrue(discharge.isHittable, "«فصل» موجود في الصف ومش بيتلمس")
        discharge.tap()
        let alert = app.alerts.firstMatch
        guard alert.waitForExistence(timeout: 15) else {
            XCTFail("the discharge question never appeared"); return
        }
        alert.buttons["فصل"].tap()

        // ١) الأثر مكتوب على الشاشة: سطر النتيجة باسم اللي اتفصل
        let result = app.descendants(matching: .any).matching(identifier: "members.result").firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 30), "سطر نتيجة الفصل ماظهرش")
        let line = result.label
        XCTAssertTrue(line.contains("تم فصل"), "سطر النتيجة مابيقولش إن العضو اتفصل: " + line)
        XCTAssertTrue(line.contains("نائب ديمو"), "سطر النتيجة مابيقولش مين اتفصل: " + line)

        // ٢) مفيش تنبيه تاني بعد القرار: التنبيه يقفل الأول، وبعدها الشاشة لازم تبقى بلا تنبيه
        // مش بنستنى اختفاء `firstMatch` لأن الاستعلام بيرجع أي تنبيه موجود، فلو واحد فضل
        // مفتوح (أو واحد تاني فتح) الاستناه بيخلص بالتايم أوت ورسالته مابتقولش إيه اللي حصل.
        // بنسيب ثانيتين، وبعدها بنقرا **عناوين** اللي على الشاشة.
        Thread.sleep(forTimeInterval: 2)
        let titles = app.alerts.allElementsBoundByIndex.map { $0.label }
        XCTAssertEqual(titles.count, 0,
                       "تنبيه لسه على الشاشة بعد القرار: " + titles.joined(separator: " | "))

        // ٣) والصف مشي من القايمة
        let gone = expectation(for: NSPredicate(format: "exists == false"),
                               evaluatedWith: discharge, handler: nil)
        wait(for: [gone], timeout: 30)
        XCTAssertFalse(discharge.exists, "«فصل» ran but the deputy stayed on the list")
    }

    /// ١٤٥ — كتيبة مفيهاش نائب: الحالة بتتطلب من بره (`SUFRA_DEMO_NO_DEPUTIES`)، والقسم بيفضل
    /// موجود بيقول إنه فاضي، وزرار دعوة النائب بيفضل في مكانه.
    func test145ABattalionWithNoDeputySaysSoInsteadOfHidingTheSection() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_NO_DEPUTIES"] = "1"
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.members", title: "الدعوات والأعضاء", in: app)

        XCTAssertTrue(app.staticTexts["members.noAdmins"].waitForExistence(timeout: 20),
                      "كتيبة مفيهاش نائب ماقالتش إنها مفيهاش نائب")
        XCTAssertFalse(app.buttons["member.remove.demo-deputy"].exists,
                       "صف النائب لسه موجود مع إن الكتيبة مفيهاش نواب")
        XCTAssertTrue(app.buttons["+ دعوة نائب مسؤول ميس"].exists,
                      "زرار دعوة النائب اختفى مع إنه الطريق الوحيد لتعيين واحد")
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

        // ١) الأثر مكتوب على الشاشة: سطر النتيجة، ومحتواه مش وجوده بس
        let result = app.descendants(matching: .any).matching(identifier: "payreq.result").firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 30), "سطر نتيجة القرار ماظهرش بعد الرفض")
        let line = result.label
        XCTAssertTrue(line.contains("الرفض اتحفظ"), "سطر النتيجة مابيقولش إن الرفض اتحفظ: " + line)
        XCTAssertTrue(line.contains("بقى مرفوض"), "سطر النتيجة مابيقولش الطلب بقى مرفوض: " + line)

        // ٢) مفيش تنبيه تاني بعد القرار. السؤال مش «فيه تنبيه دلوقتي؟» — تنبيه القرار نفسه
        // لسه بيتقفل، وده اللي خلّى الران #237 يسقط على كود سليم. السؤال: استنى التنبيه يقفل،
        // وبعدها اتأكد إن مفيش تنبيه على الشاشة.
        // مش بنستنى اختفاء `firstMatch` لأن الاستعلام بيرجع أي تنبيه موجود، فلو واحد فضل
        // مفتوح (أو واحد تاني فتح) الاستناه بيخلص بالتايم أوت ورسالته مابتقولش إيه اللي حصل.
        // بنسيب ثانيتين، وبعدها بنقرا **عناوين** اللي على الشاشة.
        Thread.sleep(forTimeInterval: 2)
        let titles = app.alerts.allElementsBoundByIndex.map { $0.label }
        XCTAssertEqual(titles.count, 0,
                       "تنبيه لسه على الشاشة بعد القرار: " + titles.joined(separator: " | "))

        // ٣) والصف مشي من «مستني قرارك»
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
