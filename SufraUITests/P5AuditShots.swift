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
        let screen = app.screenshot()
        let attachment = XCTAttachment(screenshot: screen)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: \(name)")
        print("SHOT-HASH: \(name) \(screen.shotHash)")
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

        // ١٣١ — الجملة اللي كانت بتطبع دايمًا: لو الشاشة فيها «الاختلافات» فالجملة دي ماينفعش
        // تكون موجودة. ده العيب نفسه بالنص، مش قراءة عنصر مدمج.
        let hasDifferences = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "الاختلافات")).firstMatch.exists
        let allClear = app.staticTexts["الفحص ما لقاش ملاحظات محتاجة انتباهك"].exists
        if hasDifferences {
            XCTAssertFalse(allClear, "الشاشة فيها اختلافات وسطر اللوحة بيقول مفيش")
        }

        // ١٣٢ — «آخر فحص» لازم يكون جنبه وقت: النهاردة/أمس/تاريخ
        let timeText = app.staticTexts.matching(NSPredicate(
            format: "label BEGINSWITH %@ OR label BEGINSWITH %@",
            "النهاردة", "أمس")).firstMatch
        XCTAssertTrue(timeText.exists, "«آخر فحص» مفيهوش وقت على الشاشة")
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
