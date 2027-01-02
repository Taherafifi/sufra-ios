import XCTest

/// مساعدات المسح بالشاشة (باب ٥): تطبيق الديمو، فتح صف من المزيد، والدوران على عنصر مع سحب.
/// كل بند في كلاسات المسح له `XCTAssertTrue` بسطر مستقل، والـref في السجل هو سطر البند نفسه.
extension XCTestCase {

    /// `secure`: خانات `SecureField` بتقع في `secureTextFields` مش في `textFields`، وبند زي
    /// «كلمة السر الحالية» (AccountView.swift:216) نصه زي عنوان القسم فوقه بالحرف — من غير النوع
    /// ده مفيش استعلام بيفرّق بينهم.
    /// `sheetButton`: زرار جوّه تنبيه اترسم `confirmationDialog` (بيطلع sheet مش alert، زي
    /// حذف المشترى في `BuyDetailView.swift:59-64`) — بيدوّر في `sheets` الأول وبعدين `alerts`.
    enum Door5Kind { case text, button, nav, navid, contains, textfield, secure, tab, any, alertButton, sheetButton }

    /// `env`: سويتشات ديمو إضافية بتتحدد قبل الإطلاق (زي `SUFRA_DEMO_SHORT_COUNT` أو
    /// `SUFRA_DEMO_OPEN_DAY`). كلها `#if DEBUG` في التطبيق ومالهاش وجود في الريليز.
    func door5DemoOwner(env: [String: String] = [:]) -> XCUIApplication {
        // بنود FAIL الكلاس اللي قبله مابتورّثش للكلاس اللي بعده: اللي بيخرج بـskip قبل door5Finish
        // كان بيسيب بنوده في التجميع المشترك، فالكلاس اللي بعده كان بيتفشّل ببند مش بتاعه.
        _ = Door5SweepFailures.shared.take()
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        for (key, value) in env { app.launchEnvironment[key] = value }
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
        // المطابقة كلها بـNSPredicate: الـsubscript بالاسم بيرفض أي نص أطول من ١٢٨ حرف
        // (NSInternalInconsistencyException)، وده كان بيفشّل كلاس بحاله على سطر شرح طويل.
        func target() -> XCUIElement {
            switch kind {
            case .text:
                return app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch
            case .button:
                return app.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch
            case .nav:
                return app.navigationBars.matching(NSPredicate(format: "label == %@", text)).firstMatch
            case .navid:
                // شريط التنقّل بالـidentifier: عنوان الشريط مش دايمًا بيوصل كـlabel
                return app.navigationBars.matching(NSPredicate(format: "identifier == %@", text)).firstMatch
            case .alertButton:
                // زرار جوه تنبيه: نفس الليبل موجود على زرار الصف، فالسؤال لازم يكون على التنبيه نفسه.
                // بعض التنبيهات بتترسم alert وبعضها sheet، فالاتنين بالترتيب بدل ما البند يسجّل FAIL
                // على تنبيه فتح صح.
                let inAlert = app.alerts.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch
                return inAlert.exists ? inAlert
                    : app.sheets.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch
            case .sheetButton:
                // تنبيه `confirmationDialog` بيطلع sheet: `sheets` الأول وبعدين `alerts`.
                let inSheet = app.sheets.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch
                return inSheet.exists ? inSheet
                    : app.alerts.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch
            case .textfield:
                return app.textFields.matching(
                    NSPredicate(format: "label == %@ OR placeholderValue == %@", text, text)).firstMatch
            case .secure:
                return app.secureTextFields.matching(
                    NSPredicate(format: "label == %@ OR placeholderValue == %@", text, text)).firstMatch
            case .tab:
                return app.tabBars.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch
            case .any:
                return app.descendants(matching: .any)
                    .matching(NSPredicate(format: "label == %@", text)).firstMatch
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
    /// `itemText`: نص البند الحرفي من السجل، لما يكون اللي على الشاشة نص متغيّر (زي
    /// «الفترة مفتوحة من \(days) يوم»). البحث على الشاشة بيفضل بـ`text`، والمعرّف بيتحلّ بـ`itemText`.
    func door5Record(_ app: XCUIApplication, _ kind: Door5Kind, _ text: String,
                     file: String, line: Int, swipes: Int = 12, itemText: String? = nil) -> Bool {
        let ok = door5Shown(app, kind, text, swipes: swipes)
        // سطر المعرّف أولًا: الفحص بيقارن معرّفات البنود، مش مواقعها.
        Door5ItemPrinter.line(file: file, line: line, text: itemText ?? text, ok: ok)
        print("DOOR5-ITEM \(file):\(line) \(ok ? "PASS" : "FAIL") \(text)")
        // اللوج بيطبع من test.log سطور فيها UITEST بس، فالفشل بيتطبع مرتين: مرة بالاسم اللي
        // السجل بيقروه (DOOR5-ITEM) ومرة بشكل يبان في اللوج من غير ما نلمس الـworkflow.
        // اللوج بيطبع من test.log السطور اللي فيها ITEMS44- بس (الـgrep في ios.yml)، فكل بند
        // بيتطبع مرتين: مرة بالاسم اللي السجل بيقروه (DOOR5-ITEM) ومرة ببادئة تبان في صفحة الران.
        print("ITEMS44-DOOR5 \(file):\(line) \(ok ? "PASS" : "FAIL") \(text)")
        if ok { Door5SweepFailures.shared.pass("\(file):\(line)") } else {
            Door5SweepFailures.shared.add("\(file):\(line) \(text)")
        }
        return ok
    }

    /// بند «تاب في الشريط»: التطبيق بيرسم شريطه بنفسه (DesignedTabBar) و`app.tabBars` مش بيلاقيه،
    /// فالبند بيتأكد من زرار التاب بهويته `tab.<العنوان>` زي ما كل تنقّل التستات بيعمل.
    @discardableResult
    func door5RecordTab(_ app: XCUIApplication, _ title: String, file: String, line: Int) -> Bool {
        let ok = app.tabButton(title, timeout: 30) != nil
        Door5ItemPrinter.line(file: file, line: line, text: title, ok: ok)
        print("DOOR5-ITEM \(file):\(line) \(ok ? "PASS" : "FAIL") \(title)")
        print("ITEMS44-DOOR5 \(file):\(line) \(ok ? "PASS" : "FAIL") \(title)")
        if ok { Door5SweepFailures.shared.pass("\(file):\(line)") } else {
            Door5SweepFailures.shared.add("\(file):\(line) \(title)")
        }
        return ok
    }

    /// الشيت اللي مش بيفتح في حالة الديمو بيتوثّق بند-بند بسببه: مش بيتسجل PASS ومش بيفشّل الران.
    /// `itemText`: نص البند الحرفي لما السطر يحمل أكتر من بند والسبب مش نصهم — بيطبع سطر
    /// للبند ده بس بدل ما يطبع لكل بنود السطر.
    func door5Skip(file: String, line: Int, _ reason: String, itemText: String? = nil) {
        Door5ItemPrinter.skip(file: file, line: line, reason: reason, itemText: itemText)
        print("DOOR5-SKIP \(file):\(line) \(reason)")
        // السبب لازم يبان في صفحة الران كمان، مش في الأرتيفاكت بس.
        print("ITEMS44-SKIP \(file):\(line) \(reason)")
    }

    /// بيدوس على زرار تنبيه: `sheets` الأول وبعدين `alerts` (نفس ترتيب `sheetButton`).
    func door5TapDialog(_ app: XCUIApplication, _ text: String) {
        let inSheet = app.sheets.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch
        if inSheet.exists { inSheet.tap(); return }
        app.alerts.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch.tap()
    }

    /// بيدوس على أول عنصر مطابق بالاسم — صفوف متكررة زي «دفع» و«كشف» في كل صف ضابط.
    @discardableResult
    func door5Tap(_ app: XCUIApplication, _ kind: Door5Kind, _ text: String, swipes: Int = 12) -> Bool {
        guard door5Shown(app, kind, text, swipes: swipes) else { return false }
        switch kind {
        case .text: app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch.tap()
        case .button: app.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch.tap()
        case .nav: return true
        case .navid: return true
        case .alertButton: door5TapDialog(app, text)
        case .sheetButton: door5TapDialog(app, text)
        case .contains: app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.tap()
        case .textfield:
            app.textFields.matching(NSPredicate(format: "label == %@ OR placeholderValue == %@", text, text))
                .firstMatch.tap()
        case .secure:
            app.secureTextFields.matching(NSPredicate(format: "label == %@ OR placeholderValue == %@", text, text))
                .firstMatch.tap()
        case .tab: app.tabBars.buttons.matching(NSPredicate(format: "label == %@", text)).firstMatch.tap()
        case .any:
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@", text)).firstMatch.tap()
        }
        return true
    }

    /// بيدوس على زرار الشاشة اللي ليه id (زي `buy.add` و`meal.add` و`officers.add`).
    @discardableResult
    func door5TapID(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 20) -> Bool {
        let el = app.buttons[id].firstMatch
        guard el.waitForExistence(timeout: timeout) else { return false }
        el.tap()
        return true
    }

    /// **حكم الران = كل سطور DOOR5-ITEM PASS** (قرار main بعد #614): أي بند سجّل FAIL بيفشّل
    /// التست نفسه، فالران مايطلعش أخضر وفيه FAIL مستخبي. البند اللي فشل بيتوثّق بسببه في السجل.
    func door5Finish(_ screen: String, file: StaticString = #filePath, line: UInt = #line) {
        let (failed, passed) = Door5SweepFailures.shared.takeCounted()
        // سطر الملخص بيتطبع بس لما فيه فشل: اللوج بيقف عند ٢٠٠ سطر ITEMS44- في الران الواحدة،
        // وسطر زيادة لكل كلاس بيزحم مكان بنود. البنود نفسها هي اللي لازم تبان.
        if !failed.isEmpty {
            print("ITEMS44-CLASS \(screen) pass=\(passed) fail=\(failed.count)")
        }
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
        let covered = Door5SweepFailures.shared.takePassedRefs()
        print("SHOT: DOOR5-SHOT-\(screen)")
        // اللقطة بتغطي البنود اللي اتأكدت على الشاشة قبلها: السطر ده بيربط اللقطة بالبنود بأرقامها.
        print("ITEMS44-SHOT \(screen) covers=\(covered.count) \(covered.joined(separator: " "))")
        print("SHOT-HASH: DOOR5-SHOT-\(screen) \(shot.shotHash)")
    }
}

/// تجميع بنود FAIL للران الواحد — مشترك بين كلاسات المسح في نفس التست.
final class Door5SweepFailures {
    static let shared = Door5SweepFailures()
    private var items: [String] = []
    private let lock = NSLock()
    private var passes = 0
    func add(_ item: String) { lock.lock(); items.append(item); lock.unlock() }
    private var passedRefs: [String] = []
    func pass(_ ref: String) { lock.lock(); passes += 1; passedRefs.append(ref); lock.unlock() }
    /// البنود اللي عدّت من آخر لقطة — دي اللي اللقطة بتغطيها، والسطر بيتطبع مع اللقطة نفسها.
    func takePassedRefs() -> [String] {
        lock.lock(); let out = passedRefs; passedRefs = []; lock.unlock(); return out
    }
    func take() -> [String] { takeCounted().0 }
    func takeCounted() -> ([String], Int) {
        lock.lock(); let out = items; let p = passes; items = []; passes = 0; lock.unlock()
        return (out, p)
    }
}