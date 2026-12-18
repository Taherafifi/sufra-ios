import XCTest

/// ١٣١ + ١٣٢ + ٢٠١ — شاشة «مراجعة الأرقام» و«المراجع» في وضع الديمو.
///
/// السيناريو (اتكتب قبل الكود):
/// - ١٣١: لو الشاشة فيها قسم «الاختلافات (n)» فسطر اللوحة ماينفعش يقول «الفحص ما لقاش ملاحظات».
/// - ١٣٢: «آخر فحص» بعد ما الشاشة تفتح لازم يقول وقت، مش يسيب الخانة فاضية.
/// - ٢٠١: مفتاح «جمّعها بالقسم» لازم جنبه سطر بيقول إن التجميع بالقسم بس.
final class P5AuditShots: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: \(name)")
    }

    private func demoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    @discardableResult
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 10) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
            sleep(1)
        }
        return element.exists && element.isHittable
    }

    /// صفوف «المزيد» تحت الطية، فالانتظار قبل السكرول ما بيلاقيهاش. الطريقة اللي الريبو اتعلمها:
    /// اسكرول الأول، وبعدين شوف، وبعدين دوس على عنصر متحلّ حديثًا.
    private func openMore(_ app: XCUIApplication, _ id: String, title: String) -> Bool {
        guard app.tapTab("المزيد") else {
            print("SHOT-MISS: tab المزيد did not appear")
            return false
        }
        let row = app.buttons[id].firstMatch
        let any = app.descendants(matching: .any).matching(identifier: id).firstMatch
        func scrolled(_ element: XCUIElement) -> Bool {
            if element.exists && element.isHittable { return true }
            for _ in 0..<14 {
                app.swipeUp()
                if element.exists && element.isHittable { return true }
            }
            for _ in 0..<14 {
                app.swipeDown()
                if element.exists && element.isHittable { return true }
            }
            return false
        }
        guard scrolled(row) || scrolled(any) else {
            print("SHOT-MISS: \(id) never became tappable")
            return false
        }
        if row.exists && row.isHittable { row.tap() } else if any.exists && any.isHittable { any.tap() } else { return false }
        return app.navigationBars[title].waitForExistence(timeout: 30)
    }

    func testAuditHeroAndLastRun() {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard openMore(app, "more.audit", title: "مراجعة الأرقام") else {
            XCTFail("مراجعة الأرقام did not open")
            return
        }
        XCTAssertTrue(app.otherElements["audit.root"].waitForExistence(timeout: 60)
                      || app.descendants(matching: .any).matching(identifier: "audit.root").firstMatch.exists,
                      "audit.root did not render")
        sleep(2)
        shot(app, "p5-131-132-audit-hero")

        // ١٣١ — السطر ماينفعش يطمّن وفي الشاشة اختلافات
        let subtitle = app.descendants(matching: .any).matching(identifier: "audit.hero.subtitle").firstMatch
        let hasDifferences = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "الاختلافات")).firstMatch.exists
        if subtitle.exists {
            let line = subtitle.label
            if hasDifferences {
                XCTAssertFalse(line.contains("ما لقاش"),
                               "الشاشة فيها اختلافات وسطر اللوحة بيقول مفيش: \(line)")
            }
            XCTAssertTrue(line.contains("ملاحظة") || line.contains("متسقة"), line)
        } else {
            XCTFail("audit.hero.subtitle is not on the screen")
        }

        // ١٣٢ — وقت آخر فحص
        let lastRun = app.descendants(matching: .any).matching(identifier: "audit.lastrun").firstMatch
        if lastRun.exists {
            let text = lastRun.label
            XCTAssertFalse(text.isEmpty, "«آخر فحص» فاضي")
            XCTAssertFalse(text.contains("لسه ما اتعملش"),
                           "الشاشة اتفتحت والوقت المفروض اتسجل: \(text)")
            XCTAssertTrue(text.contains("النهاردة") || text.contains("أمس") || text.contains("·"), text)
        } else {
            XCTFail("audit.lastrun is not on the screen")
        }
    }

    func testReferencesGroupingNote() {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard openMore(app, "more.references", title: "المراجع") else {
            XCTFail("المراجع did not open")
            return
        }
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "references.root").firstMatch
                        .waitForExistence(timeout: 60), "references.root did not render")
        sleep(2)
        let note = app.descendants(matching: .any).matching(identifier: "references.groupingNote").firstMatch
        XCTAssertTrue(note.exists, "سطر «التجميع بالقسم بس» مش موجود جنب المفتاح")
        if note.exists {
            XCTAssertTrue(note.label.contains("بالقسم"), note.label)
        }
        shot(app, "p5-201-references-grouping")
    }
}
