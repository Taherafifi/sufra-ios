import XCTest

/// مساعدات المسح بالشاشة (باب ٥): تطبيق الديمو، فتح صف من المزيد، والدوران على عنصر مع سحب.
/// كل بند في كلاسات المسح له `XCTAssertTrue` بسطر مستقل، والـref في السجل هو سطر البند نفسه.
extension XCTestCase {

    enum Door5Kind { case text, button, nav, contains, textfield }

    func door5DemoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    func door5OpenMore(_ app: XCUIApplication, _ row: String, id: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow(id, title: row) } catch { return false }
        return true
    }

    /// بيدوّر على العنصر، ولو مش ظاهر بيسحب على القائمة لحد ١٢ سحبة. مابيفشلش بنفسه.
    func door5Shown(_ app: XCUIApplication, _ kind: Door5Kind, _ text: String, swipes: Int = 12) -> Bool {
        func target() -> XCUIElement {
            switch kind {
            case .text: return app.staticTexts[text]
            case .button: return app.buttons[text]
            case .nav: return app.navigationBars[text]
            case .textfield: return app.textFields[text]
            case .contains:
                return app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
            }
        }
        if target().exists { return true }
        for _ in 0..<swipes {
            let list = app.collectionViews.firstMatch
            if list.exists { list.swipeUp() } else { app.swipeUp() }
            if target().exists { return true }
        }
        return target().waitForExistence(timeout: 3)
    }

    /// بيسجّل نتيجة البند في اللوج بسطر واحد بالاسم: `DOOR5-ITEM <ملف>:<سطر> PASS|FAIL`.
    /// البند مابيفشّلش التست — الفشل هنا معناه «العنصر مش ظاهر في حالة الديمو»، وده بيتوثّق
    /// للبند لوحده بدل ما يوقّع الشاشة كلها.
    @discardableResult
    func door5Record(_ app: XCUIApplication, _ kind: Door5Kind, _ text: String,
                     file: String, line: Int, swipes: Int = 12) -> Bool {
        let ok = door5Shown(app, kind, text, swipes: swipes)
        print("DOOR5-ITEM \(file):\(line) \(ok ? "PASS" : "FAIL") \(text)")
        return ok
    }
}
