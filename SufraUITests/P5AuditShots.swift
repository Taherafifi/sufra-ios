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

    /// صفوف «المزيد» تحت الطية: اسكرول الأول وبعدين شوف، وبعد الدوس أعيد لو ما فتحش (الصف اللي
    /// تحت الشريط العايم بيدوس على الشريط).
    private func openMore(_ app: XCUIApplication, _ id: String, markers: [String]) -> Bool {
        guard app.tapTab("المزيد") else {
            print("SHOT-MISS: tab المزيد did not appear")
            return false
        }
        let row = app.buttons[id].firstMatch
        func arrived() -> Bool {
            for marker in markers {
                if app.descendants(matching: .any).matching(identifier: marker).firstMatch.exists {
                    return true
                }
            }
            return false
        }
        func scrolled() -> Bool {
            if row.exists && row.isHittable { return true }
            for _ in 0..<14 {
                app.swipeUp()
                if row.exists && row.isHittable { return true }
            }
            for _ in 0..<14 {
                app.swipeDown()
                if row.exists && row.isHittable { return true }
            }
            return false
        }
        guard scrolled() else {
            print("SHOT-MISS: \(id) never became tappable")
            return false
        }
        for _ in 0..<3 {
            guard row.exists, row.isHittable else { break }
            row.tap()
            for _ in 0..<10 where !arrived() {
                Thread.sleep(forTimeInterval: 1)
            }
            if arrived() { return true }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.5)
        }
        return arrived()
    }

    func testAuditHeroAndLastRun() {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard openMore(app, "more.audit", markers: ["audit.root"]) else {
            XCTFail("مراجعة الأرقام did not open")
            return
        }
        XCTAssertTrue(app.otherElements["audit.root"].waitForExistence(timeout: 60)
                      || app.descendants(matching: .any).matching(identifier: "audit.root").firstMatch.exists,
                      "audit.root did not render")
        sleep(2)
        shot(app, "p5-131-132-audit-hero")

        // ١٣١ — كارت اللوحة عنصر واحد مدمج في شجرة الوصول، فبنقرا اللي هو بيقوله كله
        let hero = app.descendants(matching: .any).matching(identifier: "audit.hero").firstMatch
        XCTAssertTrue(hero.exists, "audit.hero is not on the screen")
        let heroText = hero.exists ? hero.label : ""
        let hasDifferences = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "الاختلافات")).firstMatch.exists
        if hasDifferences {
            XCTAssertFalse(heroText.contains("ما لقاش"),
                           "الشاشة فيها اختلافات وسطر اللوحة بيقول مفيش: \(heroText)")
        }
        XCTAssertTrue(heroText.contains("ملاحظة") || heroText.contains("متسقة"), heroText)

        // ١٣٢ — وقت آخر فحص: الصف بيقول وقت، مش لابل فاضي
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "آخر فحص")).firstMatch
        XCTAssertTrue(row.exists, "صف «آخر فحص» مش على الشاشة")
        let text = row.exists ? row.label : ""
        XCTAssertFalse(text.contains("لسه ما اتعملش"),
                       "الشاشة اتفتحت والوقت المفروض اتسجل: \(text)")
        XCTAssertTrue(text.contains("النهاردة") || text.contains("أمس") || text.contains("·"),
                      "«آخر فحص» مفيهوش وقت: \(text)")
    }

    func testReferencesGroupingNote() {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard openMore(app, "more.references", markers: ["references.root"]) else {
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
