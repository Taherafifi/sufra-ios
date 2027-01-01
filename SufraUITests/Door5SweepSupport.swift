import XCTest

/// مساعدات المسح بالشاشة (باب ٥): تطبيق الديمو، فتح صف من المزيد، والدوران على عنصر مع سحب.
/// كل بند في كلاسات المسح له `XCTAssertTrue` بسطر مستقل، والـref في السجل هو سطر البند نفسه.
extension XCTestCase {

    enum Door5Kind { case text, button, nav, contains, textfield, tab }

    func door5DemoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    func door5OpenTab(_ app: XCUIApplication, _ tab: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        return app.tapTab(tab)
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
            case .tab: return app.tabBars.buttons[text]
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
        if !ok { Door5SweepFailures.shared.add("\(file):\(line) \(text)") }
        return ok
    }

    /// **حكم الران = كل سطور DOOR5-ITEM PASS** (قرار main بعد #614): أي بند سجّل FAIL بيفشّل
    /// التست نفسه، فالران مايطلعش أخضر وفيه FAIL مستخبي. البند اللي فشل بيتوثّق بسببه في السجل.
    func door5Finish(_ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        let failed = Door5SweepFailures.shared.take()
        XCTAssertTrue(failed.isEmpty,
                      "بنود سجّلت FAIL على «\(screen)» (\(failed.count)): " + failed.joined(separator: " · "),
                      file: file, line: line)
    }

    /// لقطة الشاشة اللي بتغطي بنود «لقطة/تسجيل» المسماة على نفس الشاشة.
    /// الاسم بيدخل جدول `shots/manifest.txt` عن طريق سطر SHOT-HASH.
    func door5Shot(_ app: XCUIApplication, _ screen: String) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = "DOOR5-SHOT-\(screen)"
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: DOOR5-SHOT-\(screen)")
        print("SHOT-HASH: DOOR5-SHOT-\(screen) \(shot.shotHash)")
    }
}

/// تجميع بنود FAIL للران الواحد — مشترك بين كلاسات المسح في نفس التست.
final class Door5SweepFailures {
    static let shared = Door5SweepFailures()
    private var items: [String] = []
    private let lock = NSLock()
    func add(_ item: String) { lock.lock(); items.append(item); lock.unlock() }
    func take() -> [String] { lock.lock(); let out = items; items = []; lock.unlock(); return out }
}