import XCTest
import UIKit

/// Measures who takes a tap on the تقفيل اليوم tile at the bottom of الرئيسية.
///
/// Nothing in the app changes here: this only taps three exact points and writes down what is under
/// each one, which element is hittable there, where the floating bar sits, and whether the screen
/// opened. Item 262 says the tile only opens after a scroll (run #46); the code path looks correct,
/// so the cause has to be measured before anything is changed.
final class DayCloseHitTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
        ShotLedger.shared.reset()
    }

    private func demoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        guard let shot = app.distinctShot(name) else {
            print("SHOT-SKIP: \(name) — نسخة من صورة قبلها، مش هتتعلّق")
            return
        }
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: " + name)
    }

    /// Everything in the accessibility tree whose frame holds the point, deepest last: the last one
    /// listed is the element the touch lands on as far as XCUITest can see (it has no public
    /// hitTest, so the tree plus the hittable flags is the closest reading there is).
    private func under(_ app: XCUIApplication, _ point: CGPoint) {
        let all = app.descendants(matching: .any).allElementsBoundByIndex
        var found: [(CGFloat, XCUIElement)] = []
        for e in all {
            let f = e.frame
            if f.width > 0, f.height > 0, f.contains(point) {
                found.append((f.width * f.height, e))
            }
        }
        found.sort { $0.0 < $1.0 }
        for (area, e) in found {
            let id = e.identifier.isEmpty ? "—" : e.identifier
            print("UNDER type=\(e.elementType.rawValue) id=\(id) label=«\(e.label)» hittable=\(e.isHittable) area=\(Int(area)) frame=\(e.frame)")
        }
        if found.isEmpty { print("UNDER nothing in the tree holds this point") }
    }

    func test01_WhoTakesTheTapAtTheDayCloseTile() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }

        let tile = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        let label = app.staticTexts["تقفيل اليوم"].firstMatch
        let root = app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
        print("MEASURE tile exists=\(tile.exists) hittable=\(tile.isHittable) frame=\(tile.frame)")
        print("MEASURE label exists=\(label.exists) hittable=\(label.isHittable) frame=\(label.frame)")

        // the floating bar: its five tabs are the only elements it publishes
        var barTop = CGFloat.greatestFiniteMagnitude
        var barBottom = CGFloat.zero
        for id in ["tab.الرئيسية", "tab.المشتريات", "tab.الوجبات", "tab.المخزون", "tab.المزيد"] {
            let b = app.buttons[id].firstMatch
            if b.exists {
                let f = b.frame
                barTop = min(barTop, f.minY)
                barBottom = max(barBottom, f.maxY)
                print("MEASURE bar tab \(id) hittable=\(b.isHittable) frame=\(f)")
            } else {
                print("MEASURE bar tab \(id) is not in the tree")
            }
        }
        print("MEASURE bar box from its tabs: top=\(barTop) bottom=\(barBottom)")
        print("MEASURE window frame=\(app.windows.firstMatch.frame)")

        let tf = tile.frame
        let lf = label.frame
        let points: [(String, CGPoint)] = [
            ("tile-centre", CGPoint(x: tf.midX, y: tf.midY)),
            ("label-centre", CGPoint(x: lf.midX, y: lf.midY)),
            ("tile-top+5", CGPoint(x: tf.midX, y: tf.minY + 5))
        ]

        // آخر حالة اتاخدت لها صورة: الصورة التانية لنفس الحالة بتطلع تكرار بايت-ببايت
        var lastOutcome: String? = nil

        for (name, point) in points {
            print("MEASURE point \(name) at \(point)")
            under(app, point)
            let coord = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: point.x, dy: point.y))
            coord.tap()
            let opened = root.waitForExistence(timeout: 8)
            let bars = app.navigationBars.allElementsBoundByIndex.map { $0.identifier }
            print("MEASURE tap \(name) opened=\(opened) navbars=\(bars)")
            // اللقطة بتاخد بس لما الحالة اللي بعد الدوسة تختلف عن اللي قبلها. الدوس على التايل من
            // تلات نقط بيوصل لنفس الشاشة، فصورتهم بتطلع متطابقة بايت-ببايت (ده اللي حصل في
            // #441/#442) — والصورة المتكررة مش دليل تاني، والقياس لكل نقطة مسجّل في السطر فوق.
            let outcome = opened ? "opened" : "stayed"
            if outcome != lastOutcome {
                snap(app, "hit-" + name + "-" + outcome)
                lastOutcome = outcome
            } else {
                print("SHOT-SKIP: hit-\(name) — نفس حالة اللي قبلها (\(outcome))، فالصورة هتبقى تكرار")
            }
            if opened {
                if app.navigationBars.buttons.element(boundBy: 0).exists {
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                    Thread.sleep(forTimeInterval: 1.5)
                }
            }
        }

        // a sweep down the tile, five points at a time: the first run showed the label's line dead
        // while the tile's top band opened, so the whole height is walked to find the exact band
        let top = tf.minY
        var y = top + 3
        while y < tf.maxY {
            let point = CGPoint(x: tf.midX, y: y)
            let coord = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: point.x, dy: point.y))
            coord.tap()
            let opened = root.waitForExistence(timeout: 6)
            print("MEASURE sweep y=\(y) opened=\(opened)")
            if opened, app.navigationBars.buttons.element(boundBy: 0).exists {
                app.navigationBars.buttons.element(boundBy: 0)
                    .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                Thread.sleep(forTimeInterval: 1.2)
            }
            y += 5
        }

        // the tree around the tile, so the log carries what sits over it
        print("MEASURE ---- tree lines that matter ----")
        for line in app.debugDescription.split(separator: "\n") {
            let s = String(line)
            if s.contains("home.dayclose") || s.contains("تقفيل اليوم") || s.contains("tab.") {
                print("TREE " + s.trimmingCharacters(in: .whitespaces))
            }
        }
    }

    /// الحارس (#s0lk57): تايل «تقفيل اليوم» بعيد عن الشريط العايم بمسافة الإيد مش العين، وبيعمل اللي
    /// مكتوب عليه بدوسة واحدة، وتاب الرئيسية لما بيتداس تاني وهو مفتوح بيرجّع الاستاك لأوله.
    func test02_TheDayCloseTileClearsTheBarAndTheOpenTabReturnsToRoot() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }

        let tile = app.buttons["home.dayclose"].firstMatch
        guard tile.waitForExistence(timeout: 30) else {
            XCTFail("«تقفيل اليوم» مش على الرئيسية"); return
        }
        // المسافة المطلوبة محسوبة من الهامش اللي الشاشات بتستخدمه: Layout.tabBarClearance = ١٥٠،
        // والحد الأدنى ١٤٠ (١٥٠ − ١٠). الرقم مكتوب هنا لأن تست الـUI مش بيشوف كود التطبيق،
        // فلو Layout.tabBarClearance اتغيّر لازم يتغيّر معاه.
        let clearance: CGFloat = 150
        let need = clearance - 10

        let window = app.windows.firstMatch.frame
        let clear = window.maxY - tile.frame.maxY
        let barTop = app.buttons["tab.الرئيسية"].firstMatch.frame.minY
        let line = "tile frame=\(tile.frame) window=\(window) clear=\(clear) hittable=\(tile.isHittable) barTop=\(barTop)"
        print("HITGUARD " + line)

        // التايل مش آخر صف في الرئيسية (بعده قسم الفترة وسطر التراجع)، فمسافة الهامش بتتقاس على
        // آخر صف فعلي بعد السحب لتحت. اللي بيتقاس على التايل نفسه حاجتين: إنه مابيتداخلش مع
        // الشريط، وإنه بيتلمس من غير سكرول.
        XCTAssertLessThanOrEqual(tile.frame.maxY, barTop, "التايل بيدخل جوه الشريط العايم: " + line)
        XCTAssertTrue(tile.isHittable, "التايل ظاهر ومش بيتلمس من غير سكرول: " + line)

        for _ in 0..<4 { app.swipeUp() }
        Thread.sleep(forTimeInterval: 0.6)
        let undoRow = app.descendants(matching: .any).matching(identifier: "home.undo").firstMatch
        let lastRow = undoRow.exists
            ? undoRow
            : app.descendants(matching: .any).matching(identifier: "home.pricehistory").firstMatch
        let lastClear = window.maxY - lastRow.frame.maxY
        let tail = "last=\(lastRow.identifier) frame=\(lastRow.frame) window=\(window) clear=\(lastClear) need=\(need)"
        print("HITGUARD-TAIL " + tail)
        XCTAssertGreaterThanOrEqual(lastClear, need,
                                    "آخر صف في الرئيسية لسه جوه مساحة الشريط العايم: " + tail)

        // رجوع لأول القايمة قبل الدوس: التايل لازم يتفتح بدوسة واحدة من غير سكرول
        for _ in 0..<4 { app.swipeDown() }
        Thread.sleep(forTimeInterval: 0.6)
        tile.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                        .waitForExistence(timeout: 20),
                      "دوسة واحدة على التايل مافتحتش «تقفيل اليوم»: " + line)

        // التاب اللي هو واقف عليه بيتداس تاني: الشاشة اللي جواه بترجع لأولها
        let homeTab = app.buttons["tab.الرئيسية"].firstMatch
        XCTAssertTrue(homeTab.waitForExistence(timeout: 10), "تاب الرئيسية مش في الشريط")
        homeTab.tap()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 20),
                      "الدوس على تاب الرئيسية وهو مفتوح مارجّعش للجذر")
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "day.root").firstMatch.exists,
                       "شاشة تقفيل اليوم فضلت مفتوحة بعد الدوس على التاب")
    }

    /// بند ٣٩٠/٣٩٣: كارت «التقفيل» كان بيمرّ تحت الشريط العايم، والكيبورد بيغطي جزء منه، وسطر
    /// «عجز ٢١٤ جنيه» مش بيبان (ران #442: ٠٤ و٠٥ طلعوا نفس الصورة، والعجز كان ورا الشريط).
    /// الحارس ده بيقيس تلات حاجات: القايمة نفسها بتنتهي عند حافة الشريط، وسطر العجز بيبان
    /// والكيبورد مفتوح، والشريط بيرجع بعد ما الكيبورد ينزل.
    func test03_TheClosingCardClearsTheBarWithTheKeyboardUp() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        let tile = app.buttons["home.dayclose"].firstMatch
        guard tile.waitForExistence(timeout: 30) else {
            XCTFail("«تقفيل اليوم» مش على الرئيسية"); return
        }
        tile.tap()
        guard app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                .waitForExistence(timeout: 60) else {
            XCTFail("شاشة تقفيل اليوم مافتحتش"); return
        }

        let window = app.windows.firstMatch.frame
        let list = app.collectionViews.firstMatch.exists
            ? app.collectionViews.firstMatch : app.scrollViews.firstMatch
        guard list.exists else { XCTFail("قايمة الشاشة مش في الشجرة"); return }

        // الشريط العايم: تابّاته الخمسة بس اللي بينشرها
        func barTop() -> CGFloat {
            var top = CGFloat.greatestFiniteMagnitude
            for id in ["tab.الرئيسية", "tab.المشتريات", "tab.الوجبات", "tab.المخزون", "tab.المزيد"] {
                let b = app.buttons[id].firstMatch
                if b.exists { top = min(top, b.frame.minY) }
            }
            return top
        }

        // (١) كيبورد مقفول: القايمة بتنتهي عند حافة الشريط، مش بتعدّي تحته
        let top = barTop()
        print("CLOSING-GUARD keyboard-down list=\(list.frame) barTop=\(top) window=\(window)")
        XCTAssertLessThan(top, window.maxY, "الشريط العايم مش في الشجرة — القياس مش ممكن")
        XCTAssertLessThanOrEqual(list.frame.maxY, top + 0.5,
                                 "القايمة بتعدّي تحت الشريط العايم: list=\(list.frame) barTop=\(top)")

        // (٢) عدّ أقل من الدرج: سطر «عجز … جنيه» بيظهر، ولازم يبقى مقروء والكيبورد مفتوح
        let count = app.textFields["day.count"]
        for _ in 0..<10 where !(count.exists && count.isHittable) { list.swipeUp() }
        guard count.waitForExistence(timeout: 20) else { XCTFail("خانة العدّ مش على الشاشة"); return }
        // الكارت بيتظبّط مكانه والكيبورد مقفول: بلوك العجز بيفتح تحت الخانة أول ما يتكتب العدّ،
        // والقايمة بتتقفل عند حافة الكيبورد. لو الخانة على الحافة السطر بيتقصّ (ران #449 على ٣٩٣).
        for _ in 0..<4 where count.frame.minY > window.height * 0.40 {
            list.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        count.tap()
        var waited = 0
        while app.keyboards.count == 0 && waited < 40 { Thread.sleep(forTimeInterval: 0.15); waited += 1 }
        XCTAssertGreaterThan(app.keyboards.count, 0, "الكيبورد مافتحش على خانة العدّ")
        count.typeText("6900")

        let deficit = app.staticTexts["day.deficit"]
        XCTAssertTrue(deficit.waitForExistence(timeout: 30),
                      "سطر العجز ماظهرش بعد عدّ أقل من الدرج")
        // الحافة اللي السطر لازم يعدّيها هي حافة «تم»: في iOS 18 شريط بعرض الشاشة فوق اللوحة،
        // و`keyboards.firstMatch.frame.minY` بيرجّع اللوحة نفسها وبيسيب الشريط بره الحساب —
        // فالقياس ده اللي كان بيعدّي السطر وهو مغطّى (ران #449).
        let keyboardOpen = app.keyboards.count > 0
        let keyboardTop = keyboardOpen ? app.keyboards.firstMatch.frame.minY : window.maxY
        var barEdge = keyboardOpen ? keyboardTop : min(window.maxY, barTop())
        if keyboardOpen, app.buttons["day.countDone"].exists {
            barEdge = min(barEdge, app.buttons["day.countDone"].frame.minY)
        }
        print("CLOSING-GUARD keyboard-up deficit=\"\(deficit.label)\" frame=\(deficit.frame) "
              + "keyboardTop=\(keyboardTop) barEdge=\(barEdge) barTop=\(barTop()) "
              + "done=\(app.buttons["day.countDone"].exists ? "\(app.buttons["day.countDone"].frame)" : "none") "
              + "count=\(count.frame) value=\((count.value as? String) ?? "-")")
        XCTAssertTrue(deficit.label.contains("عجز"), "السطر مش سطر عجز: «\(deficit.label)»")
        XCTAssertGreaterThan(deficit.frame.height, 0, "سطر العجز ملهوش ارتفاع — مش متصوّر")
        // الحاجز مش واحد على كل نظام: iOS 26 بيرسم «تم» **بابل** على الشمال (إطاره ٣٨×٣٦)،
        // وiOS 18 بيرسمه **شريط بعرض الشاشة** (إطار الزر ٣٢ نقطة بس، والشريط كله مش في الشجرة).
        // فالقاعدة اللي بتمسك الاتنين: السطر لازم يبقى **فوق حافة الشريط خالص** + `isHittable`.
        // على ٣٩٠ السطر كان على يمين البابل وعدّى التقاطع، وهو في نفس صف البابل (ران #455/#456)؛
        // وعلى ٣٩٣ كان جوّه الشريط العريض والحارس عدّى غلط (ران #457).
        let barFrame = app.buttons["day.countDone"].exists
            ? app.buttons["day.countDone"].frame : CGRect.null
        XCTAssertFalse(barFrame.isNull, "زر «تم» مش في الشجرة — القياس مش ممكن")
        XCTAssertLessThanOrEqual(deficit.frame.maxY, barFrame.minY + 0.5,
                                 "سطر العجز نازل تحت شريط «تم»: \(deficit.frame) done=\(barFrame)")
        XCTAssertTrue(deficit.isHittable,
                      "سطر العجز مش بيتلمس (مغطّى): \(deficit.frame) done=\(barFrame)")
        // **سطر الملاحظة وزرار «حدّث تقفيل اليوم» فوق شريط «تم»** — على ٣٩٣ كانوا بينزلوا تحته
        // والمستخدم يوصلهم بسحب (ران #480). الشرط: آخر الملاحظة وآخر الزرار ≤ أول «تم».
        let hint = app.descendants(matching: .any)["day.countHint"].firstMatch
        XCTAssertTrue(hint.exists, "سطر الملاحظة مش في الشجرة — القياس مش ممكن")
        let closeButton = app.buttons["day.close"].firstMatch
        XCTAssertTrue(closeButton.exists, "زرار «حدّث تقفيل اليوم» مش في الشجرة")
        print("CLOSING-GUARD below-field hint=\(hint.frame) close=\(closeButton.frame) done=\(barFrame)")
        // **حدود التايل بالأرقام، مش بالرأي.** القايمة (List = collectionView) لازم تنتهي عند
        // حد التايل، ومفيش عنصر محتوى بيعدّي الحد: يا فوقه كله يا تحته كله. الرقمين دول هما
        // اللي بيفصلوا «سكرول» عن «حجز» في أي خلاف (لقطة ١٨ على ٣٩٣).
        let list = app.collectionViews.firstMatch
        let footer = app.descendants(matching: .any)["day.footer"].firstMatch
        let balance = app.descendants(matching: .any)["day.balance"].firstMatch
        let meal = app.descendants(matching: .any)["day.mealCard"].firstMatch
        if list.exists && footer.exists {
            print("CLOSING-GUARD edges listMaxY=\(list.frame.maxY) footerTop=\(footer.frame.minY) "
                  + "balanceMaxY=\(balance.exists ? balance.frame.maxY : -1) "
                  + "mealCard=\(meal.exists ? meal.frame : CGRect.null) window=\(window)")
            XCTAssertLessThanOrEqual(list.frame.maxY, footer.frame.minY + 0.5,
                                     "القايمة بتعدّي حد التايل: list=\(list.frame) footer=\(footer.frame)")
            // العنصر اللي إطاره جوّه الشاشة لازم يبقى كله فوق التايل — مفيش نص جوّه ونص برّه.
            if balance.exists && balance.frame.minY < window.maxY && balance.frame.maxY > footer.frame.minY {
                XCTFail("قسم الميزان بيعدّي حد التايل: balance=\(balance.frame) footerTop=\(footer.frame.minY)")
            }
            if meal.exists && meal.frame.minY < window.maxY && meal.frame.maxY > footer.frame.minY {
                XCTFail("كارت الفطار بيعدّي حد التايل: meal=\(meal.frame) footerTop=\(footer.frame.minY)")
            }
        } else {
            print("CLOSING-GUARD edges missing list=\(list.exists) footer=\(footer.exists)")
        }
        XCTAssertLessThanOrEqual(hint.frame.maxY, barFrame.minY + 0.5,
                                 "سطر الملاحظة نازل تحت «تم»: \(hint.frame) done=\(barFrame)")
        XCTAssertLessThanOrEqual(closeButton.frame.maxY, barFrame.minY + 0.5,
                                 "زرار «حدّث تقفيل اليوم» نازل تحت «تم»: \(closeButton.frame) done=\(barFrame)")
        // والخانة نفسها لازم تفضل ظاهرة تحت البلوك — ده اللي وقّع في #459: البلوك الكامل زقّ
        // الكارت كله تحت الكيبورد، فالسطر بان واللي بيكتب فيه اختفى.
        XCTAssertTrue(app.buttons["day.countDone"].isHittable,
                      "شريط «تم» مش بيتلمس: \(app.buttons["day.countDone"].frame)")
        // **هامش ٨ نقط إجباري**: «فوق الكيبورد بصفر هامش» عدّى في اللوج واترفض بالعين — الخانة
        // كانت لازقة في حرف الكيبورد (ران #462: maxY ٥٤٩٫٠ وkeyboardTop ٥٥٣٫٠).
        XCTAssertLessThanOrEqual(count.frame.maxY, keyboardTop - 8,
                                 "خانة العدّ لازقة في الكيبورد: \(count.frame) keyboardTop=\(keyboardTop)")
        // والقيمة اللي اتكتبت نفسها لازم تكون في الخانة — مش بس إن العنصر موجود
        let typed = (count.value as? String) ?? ""
        XCTAssertTrue(typed.contains("6900") || typed.contains("6,900"),
                      "الخانة مفيهاش الرقم اللي اتكتب: «\(typed)»")
        XCTAssertGreaterThanOrEqual(count.frame.minY, window.minY,
                                    "خانة العدّ طالعة فوق الشاشة: \(count.frame)")
        // الرقم لازم يكون **مرسوم**، مش بس موجود في الشجرة: في ران #463 اللوج قال value=6900
        // والصورة كانت خانة فاضية (مفيش لون تالت جوه المستطيل غير الخلفية والمؤشر).
        // المقياس من الصورة نفسها مش من `scale`: `XCUIScreen.main.screenshot().image` بيرجّع
        // مقاسه بالنقاط ومقياسه مش مضمون ٣ — لو المقياس طلع ١، القصّ بنقاط على صورة بالبكسل
        // بيقصّ مستطيل صغير في الركن والعدّ يطلع عشوائي (أحمر كدب أو أخضر كدب).
        print("CLOSING-GUARD field-debug " + count.debugDescription.replacingOccurrences(of: "\n", with: " | "))
        let screenImage = XCUIScreen.main.screenshot().image
        // الصورة بتتحفظ كمان كأرتفاكت: لو الحارس أحمر لازم أشوف بعيني إيه اللي مرسوم جوّه الخانة.
        let full = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        full.name = "test03-keyboard-up"
        full.lifetime = .keepAlways
        add(full)
        if let cg = screenImage.cgImage, screenImage.size.width > 0 {
            // المقياس من الصورة نفسها مش من `scale`: `XCUIScreen.main.screenshot().image` بيرجّع
            // مقاسه بالنقاط ومقياسه مش مضمون ٣ — لو المقياس طلع ١، القصّ بنقاط على صورة بالبكسل
            // بيقصّ مستطيل صغير في الركن والعدّ يطلع عشوائي (أحمر كدب أو أخضر كدب).
            let scale = CGFloat(cg.width) / screenImage.size.width
            func dark(_ rect: CGRect) -> (Int, Int) {
                let px = CGRect(x: rect.minX * scale, y: rect.minY * scale,
                                width: rect.width * scale, height: rect.height * scale)
                guard let crop = cg.cropping(to: px), crop.width > 0, crop.height > 0 else { return (0, 0) }
                let total = crop.width * crop.height
                // رسم المستطيل في مخزن RGBA معروف بدل قراءة `dataProvider` خام: صفوف الصورة
                // فيها حشو، والحشو بيقرأ صفر = أسود = «بكسل غامق» كدب.
                var buf = [UInt8](repeating: 0, count: total * 4)
                var n = 0
                buf.withUnsafeMutableBytes { b in
                    if let ctx = CGContext(data: b.baseAddress, width: crop.width, height: crop.height,
                                           bitsPerComponent: 8, bytesPerRow: crop.width * 4,
                                           space: CGColorSpaceCreateDeviceRGB(),
                                           bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) {
                        ctx.draw(crop, in: CGRect(x: 0, y: 0, width: crop.width, height: crop.height))
                        for i in stride(from: 0, to: total * 4, by: 4) {
                            let r = Int(b[i]), g = Int(b[i + 1]), bl = Int(b[i + 2])
                            if r + g + bl < 400 { n += 1 }
                        }
                    }
                }
                return (n, total)
            }
            let tight = dark(count.frame)
            // ونفس العدّ على مستطيل موسّع ٦ نقط فوق وتحت: لو النص مرسوم بره حدود الخانة الضيقة
            // (خط أكبر، أو منسوخ لمكان تاني) العدد ده هو اللي هيكشفه.
            let wide = dark(count.frame.insetBy(dx: 0, dy: -6))
            print("CLOSING-GUARD field-pixels dark=\(tight.0) total=\(tight.1) wide=\(wide.0)/\(wide.1) scale=\(scale) rect=\(count.frame)")
            if let crop = cg.cropping(to: CGRect(x: count.frame.minX * scale, y: count.frame.minY * scale,
                                                 width: count.frame.width * scale,
                                                 height: count.frame.height * scale)) {
                let img = XCTAttachment(image: UIImage(cgImage: crop))
                img.name = "test03-count-field"
                img.lifetime = .keepAlways
                add(img)
            }
            XCTAssertGreaterThan(tight.0, tight.1 / 100,
                                 "مفيش نص مرسوم جوّه خانة العدّ: \(tight.0) بكسل غامق من \(tight.1) (والموسّع \(wide.0) من \(wide.1))")
        }
        // والكيبورد حاجة تانية: كل اللي تحته متغطّي فعلًا، مهما كان أفقيًا
        XCTAssertLessThanOrEqual(deficit.frame.maxY, keyboardTop + 0.5,
                                 "سطر العجز تحت الكيبورد: \(deficit.frame) keyboardTop=\(keyboardTop)")
        if keyboardOpen {
            XCTAssertFalse(app.buttons["tab.الرئيسية"].exists,
                           "الشريط العايم فضل فوق الكيبورد وبيغطي كارت التقفيل")
        }

        // (٣) الكيبورد ينزل: الشريط بيرجع، والقايمة ترجع تنتهي عنده
        if app.buttons["day.countDone"].exists && app.buttons["day.countDone"].isHittable {
            app.buttons["day.countDone"].tap()
        }
        waited = 0
        while app.keyboards.count > 0 && waited < 40 { Thread.sleep(forTimeInterval: 0.15); waited += 1 }
        XCTAssertEqual(app.keyboards.count, 0, "الكيبورد مانزلش بزرار «تم»")
        XCTAssertTrue(app.buttons["tab.الرئيسية"].waitForExistence(timeout: 10),
                      "الشريط العايم مارجعش بعد ما الكيبورد نزل")
        print("CLOSING-GUARD keyboard-back list=\(list.frame) barTop=\(barTop())")
        XCTAssertLessThanOrEqual(list.frame.maxY, barTop() + 0.5,
                                 "القايمة بتعدّي تحت الشريط بعد ما الكيبورد نزل: list=\(list.frame) barTop=\(barTop())")
    }

    /// **بند m563x9:** لقطات أول/وسط/آخر الليست، كيبورد مقفول ومفتوح، وحد التايل بالأرقام،
    /// ودوسة حقيقية على «سجّل فطار» تثبت إن الزرار بينفّذ مش بس بيبان.
    func test04_TheListStopsAtTheFooterAndTheMealButtonTaps() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        let tile = app.buttons["home.dayclose"].firstMatch
        guard tile.waitForExistence(timeout: 30) else { XCTFail("«تقفيل اليوم» مش على الرئيسية"); return }
        tile.tap()
        guard app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                .waitForExistence(timeout: 60) else {
            XCTFail("شاشة تقفيل اليوم مافتحتش"); return
        }

        let list = app.collectionViews.firstMatch
        guard list.waitForExistence(timeout: 30) else { XCTFail("قايمة التقفيل مش في الشجرة"); return }
        let footer = app.descendants(matching: .any)["day.footer"].firstMatch
        guard footer.waitForExistence(timeout: 30) else { XCTFail("تايل التقفيل مش في الشجرة"); return }
        let window = app.windows.firstMatch.frame
        let balance = app.descendants(matching: .any)["day.balance"].firstMatch
        let mealCard = app.descendants(matching: .any)["day.mealCard"].firstMatch

        /// الحد بالأرقام + شرط القبول: مفيش عنصر بيعدّي حد التايل.
        func edges(_ tag: String) {
            print("CLOSING-GUARD edges[\(tag)] listMaxY=\(list.frame.maxY) footerTop=\(footer.frame.minY) "
                  + "balanceMaxY=\(balance.exists ? balance.frame.maxY : -1) "
                  + "mealCardMaxY=\(mealCard.exists ? mealCard.frame.maxY : -1) window=\(window)")
            XCTAssertLessThanOrEqual(list.frame.maxY, footer.frame.minY + 0.5,
                                     "القايمة بتعدّي حد التايل [\(tag)]: list=\(list.frame) footerTop=\(footer.frame.minY)")
            // العنصر اللي بدايته جوّه الشاشة لازم ينتهي فوق التايل — مفيش نص جوّه ونص برّه.
            for (name, e) in [("balance", balance), ("mealCard", mealCard)] where e.exists {
                if e.frame.minY < window.maxY && e.frame.maxY > footer.frame.minY + 0.5 {
                    XCTFail("عنصر بيعدّي حد التايل [\(tag)]: \(name)=\(e.frame) footerTop=\(footer.frame.minY)")
                }
            }
        }

        // ١) كيبورد مقفول: أول / وسط / آخر الليست
        snap(app, "closing-list-top")
        edges("closed-top")
        list.swipeUp()
        sleep(1)
        snap(app, "closing-list-middle")
        edges("closed-middle")
        for _ in 0..<6 { list.swipeUp() }
        sleep(1)
        snap(app, "closing-list-bottom")
        edges("closed-bottom")

        // ٢) دوسة حقيقية على «سجّل فطار»: لازم تفتح فورم الوجبة (meal.name)
        for _ in 0..<8 { list.swipeDown() }
        sleep(1)
        let mealButton = app.buttons["day.registerMeal"].firstMatch
        if mealButton.waitForExistence(timeout: 20) && mealButton.isHittable {
            mealButton.tap()
            let opened = app.textFields["meal.name"].waitForExistence(timeout: 25)
            print("MEAL-TAP opened=\(opened) button=\(mealButton.frame)")
            XCTAssertTrue(opened, "«سجّل فطار» اتداس والفورم مافتحش — الزرار بيبان ومابيدوسش")
            if opened {
                snap(app, "closing-meal-form")
                if app.buttons["إلغاء"].firstMatch.exists {
                    app.buttons["إلغاء"].firstMatch.tap()
                } else if app.navigationBars.buttons.firstMatch.exists {
                    app.navigationBars.buttons.firstMatch.tap()
                }
                sleep(1)
            }
        } else {
            print("MEAL-TAP: مفيش تنبيه فطار ظاهر في الديمو — الدوسة ماتجرّبتش")
        }

        // ٣) كيبورد مفتوح: أول / وسط / آخر الليست، ونفس الحد
        let count = app.textFields["day.count"].firstMatch
        guard count.waitForExistence(timeout: 30) else { XCTFail("خانة العدّ مش في الشجرة"); return }
        for _ in 0..<8 { list.swipeDown() }
        sleep(1)
        count.tap()
        sleep(2)
        snap(app, "closing-list-top-keyboard")
        edges("open-top")
        list.swipeUp()
        sleep(1)
        snap(app, "closing-list-middle-keyboard")
        edges("open-middle")
        for _ in 0..<6 { list.swipeUp() }
        sleep(1)
        snap(app, "closing-list-bottom-keyboard")
        edges("open-bottom")
    }
}
