import XCTest

/// تشخيص بند ٣ في #328 — **قراءة من الشاشة، طباعة من عملية التست**.
///
/// الران #329 طبع من جوه التطبيق، و`test.log` بيجمع stdout بتاع عملية التست بس، فالسطور ماوصلتش.
/// التست ده بيقرا نفس الأرقام من عناصر الشاشة اللي التطبيق بيرسمها، وبيطبعها من عملية التست —
/// يعني السطور بتوصل اللوج. مفيش أي تغيير في كود التطبيق، ومفيش XCTFail: ده قياس مش حكم.
final class DiagDayCloseTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    private func say(_ line: String) {
        print("ITEMS44-DC-" + line)
    }

    /// «7,114» → 7114
    private func number(_ text: String) -> Double? {
        var digits = ""
        var started = false
        for ch in text {
            if ch.isNumber || (started && (ch == "," || ch == "\u{066C}" || ch == ".")) {
                digits.append(ch)
                started = true
            } else if started {
                break
            }
        }
        guard started else { return nil }
        return Double(digits.replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "\u{066C}", with: ""))
    }

    private func label(_ id: String, in app: XCUIApplication) -> String {
        let e = app.descendants(matching: .any).matching(identifier: id).firstMatch
        return e.exists ? e.label : "(none)"
    }

    func testDiagnoseTheSplitTap() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_OPEN_DAY"] = "1"
        app.launch()

        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            say("HOME-MISSING"); return
        }

        let shortcut = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        guard shortcut.waitForExistence(timeout: 20) else { say("SHORTCUT-MISSING"); return }
        shortcut.tap()
        if !app.staticTexts["day.cash"].waitForExistence(timeout: 15) {
            say("DAYCLOSE-FIRST-TAP-DID-NOT-OPEN")
            shortcut.tap()
            _ = app.staticTexts["day.cash"].waitForExistence(timeout: 15)
        }
        guard app.staticTexts["day.cash"].exists else { say("DAYCLOSE-NEVER-OPENED"); return }

        // ١) الهيرو: الكاش في الخزنة زي ما الشاشة بتطبعه
        let heroLabel = label("day.cash", in: app)
        let before = number(heroLabel)
        say("HERO label=[\(heroLabel)] before=\(before.map { String($0) } ?? "nil")")

        // ٢) نص الخانة: «المتوقع X جنيه» — ده drawerCash زي ما الشاشة بتقوله
        let hint = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "المتوقع")).firstMatch
        let hintLabel = hint.exists ? hint.label : "(none)"
        say("HINT label=[\(hintLabel)] drawer=\(number(hintLabel).map { String($0) } ?? "nil")")

        // ٣) كتابة العدّ: before − 40
        let field = app.textFields["day.count"]
        guard field.waitForExistence(timeout: 15) else { say("COUNT-FIELD-MISSING"); return }
        field.tap()
        if !app.keyboards.element.waitForExistence(timeout: 5) {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = app.keyboards.element.waitForExistence(timeout: 5)
        }
        let typed = before.map { String(Int(($0 - 40).rounded())) } ?? ""
        if !typed.isEmpty { field.typeText(typed) }
        say("FIELD typed=[\(typed)] value=[\(String(describing: field.value))] keyboards=\(app.keyboards.count)")

        app.swipeUp()
        Thread.sleep(forTimeInterval: 1.0)

        // ٤) الحالة قبل الدوسة
        let remainingBefore = label("day.allocRemaining", in: app)
        say("BEFORE-SPLIT remaining=[\(remainingBefore)] drawer=\(number(hintLabel).map { String($0) } ?? "nil") "
            + "field=[\(String(describing: field.value))] keyboards=\(app.keyboards.count) "
            + "closeEnabled=\(app.buttons["day.close"].exists ? String(app.buttons["day.close"].isEnabled) : "missing")")

        // ٥) الزرار: إطاره، وهل هو قابل للضغط، وفين الشريط العايم
        let split = app.buttons["day.splitEven"]
        guard split.waitForExistence(timeout: 10) else { say("SPLIT-MISSING"); return }
        let window = app.windows.firstMatch.frame
        var bar = CGRect.null
        for id in ["tab.الرئيسية", "tab.المخزون", "tab.المشتريات", "tab.المزيد"] {
            let t = app.buttons[id]
            guard t.exists else { continue }
            bar = bar.isNull ? t.frame : bar.union(t.frame)
        }
        say("SPLIT frame=\(split.frame) hittable=\(split.isHittable) window=\(window) tabbar=\(bar) "
            + "keyboards=\(app.keyboards.count)")

        // ٦) الدوسة، وبعدها فورًا: الكيبورد قفل ولا لأ (أول سطر في allocateEvenly هو countFocused = false)
        split.tap()
        say("AFTER-TAP keyboards=\(app.keyboards.count)")
        Thread.sleep(forTimeInterval: 1.2)
        say("AFTER-1S keyboards=\(app.keyboards.count) remaining=[\(label("day.allocRemaining", in: app))] "
            + "closeEnabled=\(app.buttons["day.close"].exists ? String(app.buttons["day.close"].isEnabled) : "missing")")

        // ٧) وبعد ما الكيبورد يتقفل من التست: الحالة النهائية
        for _ in 0..<5 where app.keyboards.count > 0 {
            let done = app.buttons["day.countDone"]
            if done.exists { done.tap() } else { app.navigationBars.firstMatch.tap() }
            Thread.sleep(forTimeInterval: 1.0)
        }
        say("FINAL keyboards=\(app.keyboards.count) remaining=[\(label("day.allocRemaining", in: app))] "
            + "closeEnabled=\(app.buttons["day.close"].exists ? String(app.buttons["day.close"].isEnabled) : "missing") "
            + "closeHittable=\(app.buttons["day.close"].exists ? String(app.buttons["day.close"].isHittable) : "missing")")
    }
}
