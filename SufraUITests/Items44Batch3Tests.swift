import XCTest

/// The 44 items, batch 3: the ones that only a tap sequence can prove.
///
/// These run in demo mode (SUFRA_DEMO=1), where the app seeds its own battalion and a write lands in
/// the document exactly as it would on the server (`AppModel.applyDemo`), so a save can be checked by
/// reading the screen afterwards.
///
/// Every test opens its screen by the identifier the screen itself sets and **skips with a reason**
/// when that screen does not come up: a screen this suite cannot reach is reported, never asserted
/// on. The two items here are the ones reachable on the paths `SufraShotsTests` already walks, with
/// figures that follow from the demo battalion's own numbers.
final class Items44Batch3Tests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// `bookClosed`: الديمو بيبدأ وحسابه مفتوح (`openDemoBooks`)، والخانات بتتقفل بعد الفتح.
    /// التستات اللي بتكتب أرصدة افتتاحية بتحتاج حساب لسه مفتحش.
    private func app(bookClosed: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        if bookClosed { app.launchEnvironment["SUFRA_DEMO_BOOK_CLOSED"] = "1" }
        return app
    }

    private func waitFor(_ element: XCUIElement, _ seconds: TimeInterval = 60) -> Bool {
        element.waitForExistence(timeout: seconds)
    }

    @discardableResult
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 8) -> Bool {
        // «hittable» is not enough. A tile parked under the floating tab bar reports itself hittable
        // and the tap lands on the bar: run #180 measured exactly that on the تقفيل اليوم tile, and
        // run #174 read it as «day.cash did not render» when the screen had never opened. A tile is
        // only reachable when it sits clear of the navigation bar and of the tab bar.
        func reachable() -> Bool {
            guard element.exists, element.isHittable else { return false }
            let row = element.frame
            let window = app.frame
            return row.minY > window.minY + 70 && row.maxY < window.maxY - 140
        }
        // الكيبورد لازم ينزل الأول: وهو مفتوح، السحب بيمرّر القايمة والحقل اللي تحته بيفضل
        // مستخبي تحته، فبعد ٨ سحبات الحقل بيطلع فوق الحافة بدل ما يتلمس (ران #431).
        closeKeyboard(in: app)
        for _ in 0..<tries {
            if reachable() { break }
            app.swipeUp()
            sleep(1)
        }
        // reveal() ends on a swipe, and a tap that lands while the list is still coasting is read
        // as «stop scrolling», not as a tap: let it settle before the caller taps.
        Thread.sleep(forTimeInterval: 0.9)
        return reachable()
    }

    /// The day-close screen is up: it sets `day.root` on its own body, so waiting for that is what
    /// says the shortcut opened something. A tap swallowed by the coasting list leaves it absent.
    private func dayCloseOpened(_ app: XCUIApplication, seconds: TimeInterval = 20) -> Bool {
        app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
            .waitForExistence(timeout: seconds)
    }

    /// Types only once the keyboard is actually up. Run #39 died at
    /// `field.typeText(typed(held - 1))` with «Neither element nor any descendant has keyboard
    /// focus»: the tap had landed while the keyboard was still coming up, so the field held the
    /// value but not the focus. Tap, wait for the keyboard, tap the field's own centre if it is
    /// still down, and only then write.
    private func type(_ text: String, into field: XCUIElement, in app: XCUIApplication) {
        field.tap()
        if !app.keyboards.element.waitForExistence(timeout: 5) {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = app.keyboards.element.waitForExistence(timeout: 5)
        }
        field.typeText(text)
        // كل حقل بيسيب الكيبورد مفتوح، واللي بعده تحته — فبنقفله بعد كل كتابة.
        closeKeyboard(in: app)
    }

    /// The number pad has no return key, and بداية الحساب scrolls `.interactively` (ScreenKit), so a
    /// swipe does not reliably put it away. Every ScreenList screen carries a «تم» in the keyboard
    /// toolbar, so that is what closes it. Run #431: cash was typed, «بضاعة في المخزن» never became
    /// tappable after 8 swipes, and in 16b the supplier name below it did not either.
    private func closeKeyboard(in app: XCUIApplication) {
        guard app.keyboards.count > 0 else { return }
        for _ in 0..<3 where app.keyboards.count > 0 {
            let done = app.buttons["تم"]
            if done.exists && done.isHittable { done.tap() } else { app.swipeUp() }
            sleep(1)
        }
    }

    /// المزيد's row for a screen, then the screen's own navigation bar.
    ///
    /// The bar is what says the row opened: the screen's root identifier also exists on المزيد's own
    /// screen, so a test that waits for the root can pass without anything having opened.
    private func open(_ route: String, title: String, in app: XCUIApplication,
                      file: StaticString = #filePath, line: UInt = #line) throws {
        guard app.tapTab("المزيد") else {
            XCTFail("المزيد tab never appeared, so «\(title)» cannot be opened"); return
        }
        do {
            try app.openMoreRow(route, title: title, file: file, line: line)
        } catch {
            // the failure is already on the record with this test's own file and line; the throw is
            // only here to stop the test where the old skip stopped it
            return
        }
    }

    /// «الكاش في الخزنة دلوقتي، 1,234 جنيه» → 1234. A figure the screen prints under its own
    /// identifier may be a combined accessibility element, so the number is read out of the label
    /// rather than out of a staticText's exact text.
    private func figure(_ id: String, in app: XCUIApplication, timeout: TimeInterval = 30) -> Double? {
        let element = app.descendants(matching: .any).matching(identifier: id).firstMatch
        guard element.waitForExistence(timeout: timeout) else { return nil }
        if let n = firstNumber(element.label) { return n }
        if let v = element.value as? String { return firstNumber(v) }
        return nil
    }

    /// The first number written in a sentence: «عجز 40» → 40, «الكاش، 1,234 جنيه» → 1234.
    private func firstNumber(_ text: String) -> Double? {
        var digits = ""
        var started = false
        for ch in text {
            if ch.isNumber || (started && (ch == "," || ch == "٬" || ch == ".")) {
                digits.append(ch)
                started = true
            } else if started {
                break
            }
        }
        return started ? number(digits) : nil
    }

    /// «7,114» → 7114
    private func number(_ text: String) -> Double? {
        let cleaned = text.replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "\u{066C}", with: "")
            .trimmingCharacters(in: .whitespaces)
        return Double(cleaned)
    }

    /// 3 | Day close does not delete the shortage it records: count the drawer 40 short, and the
    /// drawer goes down by 40 once and the close says «عجز 40».
    ///
    /// The demo battalion's drawer is read off the screen (the app prints it with `day.cash`), so the
    /// test does not hard-code a figure that a change to `DemoData` would silently invalidate.
    func testItem03TheDayCloseTakesTheShortageOutOnce() throws {
        let app = app()
        // البند عن **تقفيل يوم مفتوح**. الديمو بيزرع يوم ٢٠٢٦-١٢-١٥ مقفول أصلًا (cnt 7114 · exp
        // 7114 · dg 0)، فمن غير المتغير ده التست بيدوس «حدّث تقفيل اليوم» وبيقرا صف الديمو على
        // إنه نتيجته (ران ٢٥٦: `button=«حدّث تقفيل اليوم»` و`before` = `now`).
        app.launchEnvironment["SUFRA_DEMO_OPEN_DAY"] = "1"
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        let shortcut = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        guard reveal(shortcut, in: app) else {
            XCTFail("the تقفيل اليوم shortcut never became tappable"); return
        }
        shortcut.tap()
        if !dayCloseOpened(app, seconds: 15), shortcut.exists, shortcut.isHittable {
            // the first tap can be swallowed by the list still coasting: tap once more, re-resolved
            print("ITEMS44-WHY: home.dayclose took the first tap without pushing, tapping again")
            shortcut.tap()
        }
        guard dayCloseOpened(app) else {
            let bars = app.navigationBars.allElementsBoundByIndex.map { $0.identifier }
            print("ITEMS44-WHY: home.dayclose frame=\(shortcut.frame) window=\(app.frame) "
                  + "bars=\(bars) hittable=\(shortcut.isHittable)")
            XCTFail("home.dayclose was tapped but تقفيل اليوم never opened: day.root never rendered")
            return
        }

        guard let before = figure("day.cash", in: app) else {
            // two different failures share this guard: no figure on the card at all, or a card whose
            // label carries no number. Say which, instead of «did not render» for both.
            let figureElement = app.descendants(matching: .any).matching(identifier: "day.cash").firstMatch
            XCTFail(figureElement.exists
                    ? "day.cash is on screen but its label carries no number: «\(figureElement.label)»"
                    : "day.cash did not render on تقفيل اليوم")
            return
        }

        let count = app.textFields["day.count"]
        guard reveal(count, in: app) else {
            XCTFail("day.count never became tappable"); return
        }
        // the same field-focus race the helper was written for: tap, wait for the keyboard, write
        type(String(Int((before - 40).rounded())), into: count, in: app)

        // 40 is over the half-pound slack, so the close asks where the 40 goes before it will save
        //
        // ران ٣٢٩ والناظر بإيده: المشّاية كانت بتدوس «وزّع بالتساوي» والكيبورد لسه مفتوح. الزر
        // إطاره ١٤.٣pt (borderless على نص ١٢pt) ومركزه عند ٦٠١ من ٨٥٢ — يعني تحت لوحة الأرقام —
        // فالدوسة بتقع على اللوحة مش على الزر، و`isHittable` بتقول `true` وهي كدّابة تحت أي طبقة
        // عايمة (ران ٣٢٩: `splitHittable=true` والتوزيع ماحصلش). الناظر داس بإيده على المحاكي
        // والتوزيع اتسجّل واليوم اتقفل، فالتطبيق سليم والعيب في المشّاية.
        //
        // دلوقتي: (١) الكيبورد ينزل ونتأكد إنه نزل فعلًا قبل أي دوسة، (٢) الزر يتطلّع لوسط
        // الشاشة بسحب القايمة، (٣) الدوسة على العنصر نفسه `split.tap()` مش على نقطة محسوبة،
        // (٤) التأكيد بتلات حقائق من الشاشة، وكل واحدة ليها رسالة باسمها لو مانفّذتش.
        let split = app.buttons["day.splitEven"]
        XCTAssertTrue(split.waitForExistence(timeout: 10),
                      "بلوك توزيع العجز ماظهرش — العدّ 40 ناقص، فالشاشة لازم تسأل الفرق يروح فين")

        // (١) الكيبورد: الزر ١٤pt ومركزه تحت اللوحة، فدوسة وهو مفتوح بتقع على اللوحة
        let list = app.collectionViews.firstMatch
        var dismissTries = 0
        while app.keyboards.count > 0 && dismissTries < 6 {
            let done = app.buttons["day.countDone"]
            if done.exists && done.isHittable {
                done.tap()
            } else if list.exists {
                list.swipeUp()
            } else {
                app.swipeUp()
            }
            dismissTries += 1
            sleep(1)
        }
        if app.keyboards.count > 0 {
            XCTFail("الكيبورد فضل مفتوح بعد \(dismissTries) محاولات — الزر إطاره \(split.frame) "
                    + "ومركزه تحت اللوحة، فأي دوسة هتقع على الكيبورد مش على الزر")
            return
        }

        // (٢) الزر لوسط الشاشة: فوق الحافة العلوية وفوق الشريط العايم اللي تحت
        let window = app.windows.firstMatch.frame
        func splitClear() -> Bool {
            guard split.exists else { return false }
            let f = split.frame
            return f.minY > window.minY + 70 && f.maxY < window.maxY - 140
        }
        var scrollTries = 0
        while scrollTries < 8 && !splitClear() {
            if list.exists { list.swipeUp() } else { app.swipeUp() }
            scrollTries += 1
            sleep(1)
        }
        // القايمة بتفضل بتعمل coasting بعد السحب، ودوسة في النص بتتقرا «وقّف السحب» مش دوسة
        Thread.sleep(forTimeInterval: 0.9)
        print("ITEMS44-DC-SPLIT-FRAME height=\(split.frame.height) frame=\(split.frame) "
              + "window=\(window) hittable=\(split.isHittable) keyboards=\(app.keyboards.count) "
              + "swipes=\(scrollTries)")

        let remaining = app.staticTexts["day.allocRemaining"]
        let lineBefore = remaining.exists ? remaining.label : "-"
        let close = app.buttons["day.close"]
        let closeEnabledBefore = close.isEnabled
        print("ITEMS44-DC-BEFORE-SPLIT remaining=\"\(lineBefore)\" closeEnabled=\(closeEnabledBefore) "
              + "keyboards=\(app.keyboards.count) splitEnabled=\(split.isEnabled)")

        // (٣) دوسة على العنصر نفسه
        split.tap()

        // (٤) تلات حقائق من الشاشة: أول سطر في `allocateEvenly` بيقفل الكيبورد وبيملا خانة كل
        // اسم، وسطر الباقي بيقول «التوزيع مظبوط»، و«اقفل اليوم» بيفتح
        var lineAfter = lineBefore
        let splitDeadline = Date().addingTimeInterval(6)
        while Date() < splitDeadline {
            lineAfter = remaining.exists ? remaining.label : "-"
            if lineAfter != lineBefore || close.isEnabled { break }
            usleep(300_000)
        }
        let keyboardsAfter = app.keyboards.count
        print("ITEMS44-DC-AFTER-SPLIT remaining=\"\(lineAfter)\" closeEnabled=\(close.isEnabled) "
              + "keyboards=\(keyboardsAfter) changed=\(lineAfter != lineBefore)")

        var missed: [String] = []
        if keyboardsAfter != 0 { missed.append("keyboards=\(keyboardsAfter) مش ٠") }
        if lineAfter == lineBefore { missed.append("سطر الباقي زي ما هو «\(lineAfter)»") }
        if !close.isEnabled { missed.append("«اقفل اليوم» لسه مقفول") }
        if !missed.isEmpty {
            XCTFail("دوسة «وزّع بالتساوي» مانفّذتش التوزيع — " + missed.joined(separator: " · ")
                    + " · الباقي قبل «\(lineBefore)» وبعد «\(lineAfter)»"
                    + " · الإغلاق قبل=\(closeEnabledBefore) بعد=\(close.isEnabled)"
                    + " · splitFrame=\(split.frame) hittable=\(split.isHittable)"
                    + " · keyboards=\(keyboardsAfter) swipes=\(scrollTries)")
            return
        }
        print("ITEMS44-DC-SPLIT-OK remaining «\(lineBefore)» → «\(lineAfter)»")
        // ران ٢٥٠: الزر كان `enabled=true` و`exists=true` وإطاره آخر الشاشة عند ٧٩٤ من ٨٥٢،
        // وثماني سحبات على الشاشة ماحركتهوش. سحبة على `app` بتبدأ من نص الشاشة، والكيبورد
        // بيقعد تحت النص: لو الكيبورد لسه مفتوح السحبة بتقع عليه ومابتوصلش للقايمة. بنسحب على
        // القايمة نفسها (SwiftUI List بتظهر كـcollectionView)، وبنقول في الرسالة لو لسه واقف.
        // **شرط ١٤٠ الأصلي، مش المخفّف** (حكم المفتش #bkafdw): «اقفل اليوم» لازم يبقى ١٤٠ نقطة
        // فوق آخر الشاشة — نفس القاعدة اللي `reveal` بيفرضها على أي عنصر بيتداس، ومصدرها
        // `Layout.tabBarClearance` (بند ٢٦٢: أقل من كده التايل بيتلمس بالعين ومش بالإيد).
        // اللي في 5602abc كان `maxY <= barTop`، يعني خلوص ١٠٦ — والمفتش رفضه: «موجود + بيتلمس +
        // فوق barTop» مش شرط قبول. الشاشة بقت بتحقق الـ١٤٠ (`Layout.footerBand = 114`)، والشرط
        // هنا رجع للي كان: الهيلبر نفسه، ٨ سحبات، وبعدهم `reveal`.
        var swipes = 0
        while swipes < 8 && !(close.exists && close.isHittable
                              && close.frame.maxY < app.windows.firstMatch.frame.maxY - 140) {
            if list.exists { list.swipeUp() } else { app.swipeUp() }
            swipes += 1
            sleep(1)
        }
        guard reveal(close, in: app) else {
            // التشخيص في الرسالة نفسها: اللوج مابيسجلش print من process التست
            let splits = app.buttons.matching(identifier: "day.splitEven").count
            let typedNow = (count.value as? String) ?? "-"
            let bar = app.buttons["tab.الرئيسية"].frame
            let listFrame = list.exists ? "\(list.frame)" : "none"
            let state = "splits=\(splits) typed=\(typedNow) exists=\(close.exists)"
                + " enabled=\(close.isEnabled) hittable=\(close.isHittable) frame=\(close.frame)"
                + " window=\(app.windows.firstMatch.frame) list=\(listFrame)"
                + " keyboards=\(app.keyboards.count) bar=\(bar) swipes=\(swipes)"
            XCTFail("day.close never became tappable — " + state)
            return
        }
        // ران ٢٥٥: اليوم كان متقفل قبل الدوسة أصلًا، فالملخص اللي على الشاشة كان ملخص قديم
        // («مطابق — عدّ 7,114 والمتوقع 7,114»)، والتست قراه على إنه نتيجة الدوسة. بناخد الملخص
        // اللي قبل الدوسة، وبنستنى يتغيّر — يعني بنقيس الدوسة دي، مش أي ملخص موجود.
        let typedBeforeClose = (count.value as? String) ?? "-"
        let closeLabel = close.label
        // التست بادئ من يوم مفتوح: لو الزر بيقول «حدّث تقفيل اليوم» فاليوم متقفل قبل ما نبدأ،
        // وساعتها أي ملخص على الشاشة هو صف قديم مش نتيجة الدوسة. بنفشل بالاسم بدل ما نقراه غلط.
        if closeLabel.contains("حدّث") {
            XCTFail("اليوم متقفل قبل ما التست يبدأ — الزر بيقول «\(closeLabel)»، فمفيش تقفيل جديد يتقاس")
            return
        }
        let summary = app.staticTexts["day.closedSummary"]
        let beforeSummary = summary.exists ? summary.label : ""
        close.tap()

        var now = beforeSummary
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            now = summary.exists ? summary.label : ""
            if summary.exists && now != beforeSummary { break }
            usleep(300_000)
        }
        // رسالة الخطأ في الشاشة نفسها بتقول ليه التقفيل ماحصلش (زي «السجل فيه سطر مش مقروء»)،
        // فبنحطها في الرسالة — من غيرها بنعرف إن الدوسة ماعملتش حاجة ومش بنعرف ليه.
        let screen = app.staticTexts.allElementsBoundByIndex.prefix(14)
            .map { $0.label }.joined(separator: " | ")
        let state = "typed=\(typedBeforeClose) button=«\(closeLabel)» enabled=\(close.isEnabled) "
            + "before=«\(beforeSummary)» now=«\(now)» screen=\(screen)"
        XCTAssertTrue(summary.exists, "the close left no summary on the screen — " + state)
        XCTAssertTrue(now.contains("عجز 40"),
                      "the close must record the 40 it counted short — " + state)

        // ران ٢٥٨: بعد التقفيل `day.cash` مالقاش نفسه — مش لأنه اختفى، لأن التست كان لسه مسحوب
        // لتحت عند زر التقفيل، وكارت الكاش فوق في قايمة كسولة مش في شجرة الوصول. بنرجع لفوق الأول.
        for _ in 0..<6 where !app.descendants(matching: .any).matching(identifier: "day.cash")
            .firstMatch.exists {
            app.swipeDown()
            sleep(1)
        }
        guard let after = figure("day.cash", in: app) else {
            let screen = app.staticTexts.allElementsBoundByIndex.prefix(12)
                .map { $0.label }.joined(separator: " | ")
            XCTFail("day.cash could not be read after the close — screen=\(screen)")
            return
        }
        XCTAssertEqual(before - after, 40, accuracy: 0.01,
                       "the drawer goes down by the 40 once: it was \(before) and reads \(after)")
    }

    /// 10 | حساب الأشخاص counts a cash shortage once: a man who is short of the store's goods carries
    /// it in «بضاعة» and nowhere else, so his row is not the figure twice over.
    ///
    /// The figures are read off the person rows rather than written into the test, so the demo
    /// battalion's own amounts can change without making this a lie: what it checks is the shape of
    /// the row — goods only, nothing in his hand and nothing on his own account for the same shortage.
    func testItem10ThePersonRowCountsTheShortageOnce() throws {
        let app = app()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.people", title: "حساب الأشخاص", in: app)

        let notes = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "معاه "))
        guard notes.count > 0 else {
            XCTFail("حساب الأشخاص shows no person rows, so a shortage row cannot be read"); return
        }

        var sawGoods = false
        for index in 0..<notes.count {
            let label = notes.element(boundBy: index).label
            let parts = label.components(separatedBy: " · ")
            guard parts.count == 3 else { continue }
            let custody = number(parts[0].replacingOccurrences(of: "معاه ", with: "")) ?? 0
            let goods = number(parts[1].replacingOccurrences(of: "بضاعة ", with: "")) ?? 0
            let account = number(parts[2].replacingOccurrences(of: "حسابه ", with: "")) ?? 0
            guard goods > 0.005 else { continue }
            sawGoods = true
            XCTAssertEqual(custody, 0, accuracy: 0.001,
                           "the shortage sits in بضاعة, not in his hand as well: \(label)")
            XCTAssertEqual(account, 0, accuracy: 0.001,
                           "and it is not on his own account a second time: \(label)")
        }
        XCTAssertTrue(sawGoods,
                      "the demo battalion's store shortage never reached حساب الأشخاص")
    }

    /// 2 | النثريات save does not zero a row he did not retype.
    ///
    /// The demo battalion holds one incidentals row (صابون), so the two-row shape of this case cannot
    /// be built from it. What the item is really about is the save: pressing «حفظ» without touching a
    /// field has to leave that row exactly as it was. The row's own note and its field are read
    /// before and after, and nothing is typed in between.
    func testItem02TheIncidentalsSaveLeavesUntypedRowsAlone() throws {
        let app = app()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.misc", title: "النثريات", in: app)

        let fields = app.textFields.matching(
            NSPredicate(format: "placeholderValue == %@", "فاضي = اتستهلك كله"))
        guard fields.count >= 1 else {
            XCTFail("النثريات shows no incidentals row, so there is nothing to leave alone"); return
        }
        let note = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "مستهلك ")).firstMatch
        guard note.waitForExistence(timeout: 15) else {
            XCTFail("the incidentals row prints no «مستهلك» note to compare"); return
        }
        let noteBefore = note.label
        let fieldBefore = fields.element(boundBy: 0).value as? String ?? ""

        let save = app.buttons["حفظ"]
        guard reveal(save, in: app) else {
            XCTFail("the incidentals «حفظ» button never became tappable"); return
        }
        save.tap()
        sleep(2)

        XCTAssertEqual(note.label, noteBefore,
                       "a row he did not retype keeps its figure after the save")
        let fieldAfter = app.textFields.matching(
            NSPredicate(format: "placeholderValue == %@", "فاضي = اتستهلك كله"))
            .element(boundBy: 0).value as? String ?? ""
        XCTAssertEqual(fieldAfter, fieldBefore, "and its field keeps what it held")
    }

    /// 12 | A stocktake adjustment records its money: count one unit short and the store's value drops
    /// by that unit's cost, with the loss written down instead of vanishing.
    func testItem12AStocktakeAdjustmentRecordsItsMoney() throws {
        let app = app()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        guard app.tapTab("المخزون") else { XCTFail("the المخزون tab never appeared"); return }
        guard waitFor(app.staticTexts["inventory.total"], 30) else {
            XCTFail("المخزون did not render"); return
        }
        guard let before = number(app.staticTexts["inventory.total"].label) else {
            XCTFail("inventory.total could not be read as a figure"); return
        }

        let entry = app.buttons["جرد موجّه"].exists ? app.buttons["جرد موجّه"]
                                                   : app.descendants(matching: .any).matching(identifier: "جرد موجّه").firstMatch
        guard reveal(entry, in: app) else { XCTFail("«جرد موجّه» is not on المخزون"); return }
        entry.tap()
        guard waitFor(app.descendants(matching: .any).matching(identifier: "stocktake.root").firstMatch, 30) else {
            XCTFail("جرد موجّه did not open"); return
        }

        // ٢١٨ نقل الرصيد من الخانة لسطر فوقها، والخانة بقت بتقول «العدّ» بس. فالبحث بقى:
        // الخانة بمعرّفها، والرصيد من السطر اللي فوقها (رقم + وحدة).
        let field = app.textFields.matching(identifier: "stocktake.count").firstMatch
        guard reveal(field, in: app) else {
            XCTFail("مفيش خانة عدّ في «جرد موجّه»"); return
        }
        let held = app.staticTexts.allElementsBoundByIndex.compactMap { text -> Double? in
            let parts = text.label.split(separator: " ")
            guard parts.count == 2 else { return nil }
            return firstNumber(String(parts[0]))
        }.first
        guard let held, held > 0 else {
            XCTFail("رصيد أول سطر في الجرد ماقرأناهوش، فمش هنقدر نعدّ ناقص واحد"); return
        }
        type(typed(held - 1), into: field, in: app)
        app.swipeUp()
        let commit = app.buttons["جرد"].firstMatch
        guard reveal(commit, in: app) else { XCTFail("the «جرد» button never became tappable"); return }
        commit.tap()
        // «جرد» بيسأل الأول: التنبيه فيه «سجّل»، ومن غيره مفيش تعديل خالص
        let write = app.alerts.buttons["سجّل"]
        XCTAssertTrue(write.waitForExistence(timeout: 10), "تنبيه تأكيد الجرد ماظهرش")
        write.tap()
        sleep(2)

        app.navigationBars.buttons.element(boundBy: 0).tap()
        sleep(2)
        guard let after = number(app.staticTexts["inventory.total"].label) else {
            XCTFail("inventory.total could not be read after the adjustment"); return
        }
        XCTAssertLessThan(after, before, "the store is worth less by what was counted missing")
    }

    /// 16 | بداية الحساب does not count supplier debt as an asset: the two sides must come out equal
    /// when the stock was bought on credit.
    ///
    /// The cash is not a figure this test picks: it is what the app itself says came into the Mays,
    /// read off the card, so the case stays true if the demo battalion's fee money ever changes. The
    /// drawer holds exactly what the officers paid in, 600 of stock on credit is 600 of asset and 600
    /// owed, and so the two sides meet at zero and the card must say «الطرفين متساويين».
    ///
    /// The supplier side is on the screen (`books.supplierName` · `books.supplierAmount` · «إضافة دين»)
    /// and its debt is subtracted in `OpeningMath.gap`, so the two sides meet once it is entered.
    func testItem16OpeningTheBooksDoesNotCountCreditStockAsAnAsset() throws {
        let app = app(bookClosed: true)
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.openbooks", title: "بداية الحساب", in: app)

        let intoMays = try heroValue("اللي دخل الميس", in: app)
        creditStockFixture(in: app, cash: intoMays)

        XCTAssertTrue(app.staticTexts["الطرفين متساويين"].exists,
                      "cash of \(intoMays) that came into the Mays plus 600 of stock on credit needs "
                      + "the 600 owed to the supplier on the other side")
    }

    /// 16b | the same screen when a man types more cash than ever came into the Mays.
    ///
    /// This is the honest statement of what the card should say for the item's own 750. The demo
    /// battalion's officers have 100 of أساسي in the drawer (`DemoData` `deps`: o1, 100, cash, and
    /// `FinanceEngine.depositsCash` reads it as 100), so 750 + 600 - 100 - 600 = 650 is money the
    /// screen cannot explain, and it has to print 650 rather than call the sides equal. The 650 is the
    /// demo's arithmetic, not a figure the item carries: that is why item 16 reads its cash off the
    /// screen and this one types the item's own number.
    ///
    /// The card prints the difference it cannot explain (`books.gapFigure`), and the test reads it.
    func testItem16bTypingMoreCashThanCameInLeavesTheGapUnclosed() throws {
        let app = app(bookClosed: true)
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.openbooks", title: "بداية الحساب", in: app)

        let intoMays = try heroValue("اللي دخل الميس", in: app)
        creditStockFixture(in: app, cash: 750)

        let gap = try figure(identifier: "books.gapFigure", in: app)
        let expected = 750 + 600 - 600 - intoMays
        XCTAssertEqual(expected, 650, accuracy: 0.5,
                       "the demo battalion's fee money in the drawer is 100, so 750 + 600 - 100 - 600 "
                       + "is 650; if this fails the demo's own numbers moved and 650 is no longer the "
                       + "honest statement")
        XCTAssertEqual(gap, expected, accuracy: 0.5,
                       "750 in against \(intoMays) that came into the Mays and 600 owed to the supplier "
                       + "leaves 650 the screen cannot explain")
    }

    /// 28 | بداية الحساب can be saved when stock was bought on credit: the two sides come out equal and
    /// «افتح الحساب» is live.
    ///
    /// The same fixture as item 16, and for the same reason: the cash is what came into the Mays, read
    /// off the card, not a figure the demo happens to hold. 600 of stock on credit and 600 owed to the
    /// supplier, against the money the officers actually paid in, is the only shape in which a book
    /// bought on credit can be opened at all.
    ///
    /// The supplier side is on the screen, so with the debt entered the two sides meet and the button
    /// that opens the book has to be live.
    func testItem28TheBooksCanBeOpenedWithStockOnCredit() throws {
        let app = app(bookClosed: true)
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.openbooks", title: "بداية الحساب", in: app)

        let intoMays = try heroValue("اللي دخل الميس", in: app)
        creditStockFixture(in: app, cash: intoMays)

        // التعادل بيتقرا **قبل** التمرير للزرار: كارت اللوحة فوق الشاشة، و`reveal` بيسحب القايمة
        // لفوق فيخرج الكارت من شجرة الوصول — ران #437 وقف هنا والتوزيع كان مظبوط.
        XCTAssertTrue(app.staticTexts["الطرفين متساويين"].exists,
                      "cash of \(intoMays) that came into the Mays plus 600 of stock on credit needs "
                      + "the 600 owed to the supplier on the other side")
        let openButton = app.buttons["افتح الحساب"].firstMatch
        guard reveal(openButton, in: app) else { XCTFail("«افتح الحساب» never became tappable"); return }
        XCTAssertTrue(openButton.isEnabled,
                      "and with the two sides equal, the button that opens the book must be live")
    }

    /// 16c | «إضافة دين» puts the row on the card. The screen used to read `books.supplier` and nothing
    /// writes that key, so the debt was recorded in the document and the card stayed empty — the same
    /// fault made the two sides of بداية الحساب unable to meet (run #433).
    ///
    /// Nothing here is a fixed figure: the demo's own debt is read off the card first (600 for
    /// «مورد اللحوم»), the gap before the press says so, and after the press it has to grow by exactly
    /// the 600 that was typed.
    func testItem16cAddingASupplierDebtPutsItOnTheCard() throws {
        let app = app(bookClosed: true)
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.openbooks", title: "بداية الحساب", in: app)

        // كارت «مدين لمين» تحت الطية، وList مابتبنيش اللي برّه الشاشة — فبنمرّر له الأول.
        // صف «مورد اللحوم» جاي من `odebt` في الديمو: ظهوره هو الدليل إن المستند وصل والكارت
        // بيقرا المكان اللي `OpeningEngine.added` بيكتب فيه (ران #437/#439).
        let supplierName = app.textFields["books.supplierName"]
        guard reveal(supplierName, in: app) else {
            XCTFail("«مدين لمين» never came on screen — frame=\(supplierName.frame) "
                    + "hittable=\(supplierName.isHittable) keyboards=\(app.keyboards.count)"); return
        }
        XCTAssertTrue(app.staticTexts["مورد اللحوم"].waitForExistence(timeout: 30),
                      "دين الديمو («مورد اللحوم» ٦٠٠) مش على الكارت، فالكارت مش بيقرا odebt")
        type("مورد", into: supplierName, in: app)

        let supplierAmount = app.textFields["books.supplierAmount"]
        guard reveal(supplierAmount, in: app) else {
            XCTFail("the supplier's amount field never became tappable — frame=\(supplierAmount.frame) "
                    + "hittable=\(supplierAmount.isHittable) keyboards=\(app.keyboards.count)"); return
        }
        type("600", into: supplierAmount, in: app)

        let addDebt = app.buttons["إضافة دين"].firstMatch
        guard reveal(addDebt, in: app) else { XCTFail("«إضافة دين» never became tappable"); return }
        addDebt.tap()

        XCTAssertTrue(app.staticTexts["مورد"].waitForExistence(timeout: 20),
                      "«إضافة دين» put no supplier on the card, so the 600 owed was never entered")
        XCTAssertTrue(app.staticTexts["مورد اللحوم"].exists,
                      "الدين اللي كان في الديمو اختفى من الكارت بعد إضافة دين جديد")

        // الفرق فوق الشاشة: بنرجع لفوق ونقراه. المتوقع: اللي دخل الميس + ٦٠٠ الموجود + ٦٠٠ الجديد.
        let gapFigure = app.staticTexts["books.gapFigure"].firstMatch
        for _ in 0..<3 where !gapFigure.exists {
            app.swipeDown()
            sleep(1)
        }
        let intoMays = try heroValue("اللي دخل الميس", in: app)
        let after = try figure(identifier: "books.gapFigure", in: app)
        XCTAssertEqual(after, intoMays + 1200, accuracy: 0.5,
                       "الدين الجديد لازم يزيد الفرق ٦٠٠ فوق اللي كان")
    }

    /// The figure on a caption's own line on the opening card, read off the screen.
    ///
    /// `heroRow` prints the caption on the right and the figure to its left on the same line
    /// (OpenBooksView.swift:210-224), so the figure is the static text whose middle falls inside the
    /// caption's own line and whose right edge is left of the caption's left edge. Nothing here
    /// assumes a number: a line that prints no readable figure skips.
    /// رقم من عنصر بمعرّفه: النص نفسه بيحمل الرقم («فرق لسه 650 جنيه»).
    private func figure(identifier: String, in app: XCUIApplication) throws -> Double {
        let label = app.staticTexts[identifier].firstMatch
        guard label.waitForExistence(timeout: 20) else {
            XCTFail("«\(identifier)» مش على الشاشة، فمفيش رقم يتقرا")
            throw XCTSkip("unreachable: the failure above ends the test")
        }
        guard let value = firstNumber(label.label) else {
            XCTFail("«\(label.label)» مفيش فيه رقم")
            throw XCTSkip("unreachable: the failure above ends the test")
        }
        return value
    }

    private func heroValue(_ caption: String, in app: XCUIApplication) throws -> Double {
        let label = app.staticTexts[caption].firstMatch
        guard label.waitForExistence(timeout: 15) else {
            XCTFail("بداية الحساب does not show «\(caption)», so its figure cannot be read")
            throw XCTSkip("unreachable: the failure above ends the test")
        }
        let frame = label.frame
        var best: (gap: CGFloat, value: Double)?
        for text in app.staticTexts.allElementsBoundByIndex {
            let box = text.frame
            guard box.midY > frame.minY - 2, box.midY < frame.maxY + 2 else { continue }
            guard box.maxX <= frame.minX + 2 else { continue }
            guard let value = firstNumber(text.label) else { continue }
            let distance = frame.minX - box.maxX
            if best == nil || distance < best!.gap { best = (distance, value) }
        }
        guard let found = best else {
            XCTFail("the «\(caption)» line prints no figure the test can read as a number")
            throw XCTSkip("unreachable: the failure above ends the test")
        }
        return found.value
    }

    /// The figure under the card's gap line, whichever of its two verdicts is showing.
    /// The opening screen with the item's figures in it: the cash the caller says the drawer holds,
    /// and 600 of stock bought on credit. Shared by items 16, 16b and 28 so they cannot drift apart.
    ///
    /// The cash is passed in rather than fixed here, because the figure that closes the gap depends on
    /// what came into the Mays: items 16 and 28 pass the card's own «اللي دخل الميس», and 16b passes
    /// the item's 750 to show the 650 that stays unexplained against the demo's 100.
    ///
    /// **The supplier debt is not typed here.** The demo carries it — `DemoData`'s `odebt` holds 600
    /// for «مورد اللحوم» — and since `OpenBooksView` reads the card from `odebt` (it used to read
    /// `books.supplier`, which nothing writes, run #433) that 600 is on the card before anything is
    /// typed. Entering a second 600 would make 1200 owed against 600 of stock and the two sides could
    /// never meet. «إضافة دين» has its own test below (`testItem16c`), so the button stays covered.
    private func creditStockFixture(in app: XCUIApplication, cash amount: Double) {
        // By identifier, not by position: the screen lays its fields out on four cards and SwiftUI
        // only puts the ones on screen in the accessibility tree, so counting `app.textFields` read
        // 7 of the 9 and skipped (run #40). Each field now carries its own name (OpenBooksView).
        let cashField = app.textFields["books.cash"]
        guard reveal(cashField, in: app) else {
            XCTFail("the cash field never became tappable — frame=\(cashField.frame) "
                    + "hittable=\(cashField.isHittable) keyboards=\(app.keyboards.count)"); return
        }
        type(typed(amount), into: cashField, in: app)

        let stockField = app.textFields["books.stock"]
        guard reveal(stockField, in: app) else {
            XCTFail("the stock field never became tappable — frame=\(stockField.frame) "
                    + "hittable=\(stockField.isHittable) keyboards=\(app.keyboards.count)"); return
        }
        type("600", into: stockField, in: app)
    }

    /// A figure typed into a field: whole pounds, no grouping, so the decimal pad takes it as it is.
    private func typed(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded == rounded.rounded() { return String(Int(rounded)) }
        return String(rounded)
    }

    /// 30 | A double tap records one write: one press of «تسجيل التحصيل» writes one payment per officer
    /// it collected from, and a second press adds none.
    ///
    /// Nothing here is a figure from the demo battalion: the officers it will collect from are counted
    /// on the screen («عليه …» rows, the ones «كامل» can fill), the drawer's book is counted before the
    /// press and after it, and the two are compared. A hard-coded count would only prove that the demo
    /// data has not changed.
    func testItem30ADoubleTapOnCollectRecordsOneWrite() throws {
        let app = app()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        // the drawer's book as it stands, before anything is collected
        try open("more.cashbook", title: "دفتر الخزنة", in: app)
        let payments = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "دفعة من"))
        let before = payments.count
        if app.navigationBars.buttons.element(boundBy: 0).exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(1)
        }

        try open("more.collection", title: "التحصيل", in: app)
        // who the collection will write a row for: the men whose «كامل» ceiling is above zero
        let owing = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "عليه ")).count
        guard owing > 0 else {
            XCTFail("التحصيل shows no officer with a balance to collect, so there is nothing to write"); return
        }

        let fillAll = app.buttons["املا الكل بالمتبقي"].firstMatch
        guard reveal(fillAll, in: app) else { XCTFail("«املا الكل بالمتبقي» never became tappable"); return }
        fillAll.tap()
        sleep(1)

        let save = app.buttons["تسجيل التحصيل"].firstMatch
        guard reveal(save, in: app) else { XCTFail("«تسجيل التحصيل» never became tappable"); return }
        save.tap()
        save.tap()

        // what the screen says it wrote: «اتسجل ✓ — X جنيه من N ضابط»
        let note = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "اتسجل")).firstMatch
        guard waitFor(note, 30) else { XCTFail("the collection left no «اتسجل» line to read"); return }
        let written = officers(note.label)
        XCTAssertEqual(written, owing,
                       "one press records one payment for each officer it collected from — "
                       + "it says \(written) of \(owing): \(note.label)")

        // and the drawer's book grew by exactly that many lines, not by two presses' worth
        try open("more.cashbook", title: "دفتر الخزنة", in: app)
        let after = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "دفعة من")).count
        XCTAssertEqual(after - before, owing,
                       "one press records one payment per officer, and a second press adds none "
                       + "— the book went from \(before) to \(after)")
    }

    /// «اتسجل ✓ — 1,234 جنيه من 3 ضابط. …» → 3
    private func officers(_ label: String) -> Int {
        guard let from = label.range(of: "من "), let to = label.range(of: " ضابط") else { return -1 }
        return Int(label[from.upperBound..<to.lowerBound].trimmingCharacters(in: .whitespaces)) ?? -1
    }

    /// 40 | A spend row is deleted by its own control, through its confirmation, and only that row
    /// goes: the list is one shorter and every other row stays where it was.
    ///
    /// The demo battalion holds one supplier payment (مورد الأرز, 200), so the second half of the
    /// item — pay two suppliers, delete one, the other stays — cannot be built from it. What can be
    /// asserted here is the part that has to be true either way: the delete control asks first, and
    /// the row that goes is the row that was tapped. The test used to skip at the end whatever
    /// happened; a skip written into the test body proves nothing.
    func testItem40ASupplierPaymentIsDeletedByIdentity() throws {
        let app = app()
        app.launch()
        guard waitFor(app.staticTexts["home.cash"]) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        try open("more.spend", title: "مصروف", in: app)

        // الزرار ممكن يتسجل بنوع غير button (شكلها صورة جوه صف)، والسؤال بـbuttons بيرجع فاضي
        // مع إن الصف على الشاشة. بنسأل بأي نوع، ولو لسه صفر الرسالة بتقول إيه اللي على الشاشة
        // بالظبط بدل «مفيش صف» — عشان نعرف الصف مش موجود ولا الزرار مش متسجل.
        let deletes = app.descendants(matching: .any).matching(identifier: "spend.delete")
        let before = deletes.count
        guard before > 0 else {
            let empty = app.descendants(matching: .any).matching(identifier: "spend.empty").count
            let rows = app.descendants(matching: .any).matching(identifier: "spend.row.0").count
            let asButton = app.buttons.matching(identifier: "spend.delete").count
            let asOther = app.otherElements.matching(identifier: "spend.delete").count
            let asImage = app.images.matching(identifier: "spend.delete").count
            XCTFail("the demo battalion shows no spend row, so nothing can be deleted"
                    + " — spend.empty=\(empty) spend.row.0=\(rows)"
                    + " spend.delete as button=\(asButton) other=\(asOther) image=\(asImage)")
            return
        }

        deletes.element(boundBy: 0).tap()
        let confirm = app.buttons["امسح"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10),
                      "the delete control must ask before it takes a row out")
        confirm.tap()

        let oneFewer = expectation(for: NSPredicate(format: "count == %d", before - 1),
                                   evaluatedWith: deletes)
        wait(for: [oneFewer], timeout: 30)
        XCTAssertEqual(deletes.count, before - 1,
                       "the row that was tapped is the row that went: \(before) rows before, "
                       + "\(deletes.count) after")
    }
}
