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
        // **إطار الـList في XCUITest هو نافذة الشاشة** (list.maxY = 844.0 على ٣٩٠×٨٤٤ — قياس #523)،
        // فالشرط على `list.frame.maxY` مستحيل يعدّي بالبنية، وده اللي كان بيحمّر التست من غير عيب
        // على الشاشة (٢ على 5602abc، ٤ على 3087de7، ٣ على 87d6f2f). الحد اللي بيتقاس هو **حافة
        // التايل**: التايل آخر باند في الشاشة، فلازم يقف فوق الشريط العايم مش تحته.
        let footerEarly = app.descendants(matching: .any)["day.footer"].firstMatch
        XCTAssertTrue(footerEarly.exists, "تايل التقفيل مش في الشجرة — القياس مش ممكن")
        if footerEarly.exists {
            XCTAssertLessThanOrEqual(footerEarly.frame.maxY, top + 0.5,
                                     "التايل نازل تحت الشريط العايم: footer=\(footerEarly.frame) barTop=\(top)")
        }

        // (٢) عدّ أقل من الدرج: سطر «عجز … جنيه» بيظهر، ولازم يبقى مقروء والكيبورد مفتوح
        let count = app.textFields["day.count"]
        // **مفيش سحب هنا، وده قرار مش سهو.** خانة العدّ جوّه التايل الثابت (`closeFooter`)، مش صف
        // في القايمة: موضعها ما بيتغيّرش بالسحب، فكان فيه لوبين (١٠ محاولات + ٤ محاولات) شرطهم
        // (`count.isHittable` و`count.frame.minY > 40% من الشاشة`) مستحيل يتغيّر — كود ميت بيشتغل
        // صح بالحظ. اتشالوا، والشرط اللي بيمسك الغياب هو `waitForExistence` اللي تحت.
        guard count.waitForExistence(timeout: 20) else { XCTFail("خانة العدّ مش على الشاشة"); return }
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
        // سطر الملاحظة بيتشال والكيبورد مفتوح (التايل بيتقصّر): غيابه هو السلوك الصح.
        let hint = app.descendants(matching: .any)["day.countHint"].firstMatch
        XCTAssertFalse(hint.exists, "سطر الملاحظة لسه ظاهر والكيبورد مفتوح — التايل ماقصّرش")
        let closeButton = app.buttons["day.close"].firstMatch
        XCTAssertTrue(closeButton.exists, "زرار «حدّث تقفيل اليوم» مش في الشجرة")
        print("CLOSING-GUARD below-field hintExists=\(hint.exists) close=\(closeButton.frame) done=\(barFrame)")
        // **حدود التايل بالأرقام، مش بالرأي.** القايمة (List = collectionView) لازم تنتهي عند
        // حد التايل، ومفيش عنصر محتوى بيعدّي الحد: يا فوقه كله يا تحته كله. الرقمين دول هما
        // اللي بفصلوا «سكرول» عن «حجز» في أي خلاف (لقطة ١٨ على ٣٩٣).
        // (`list` اتعرّفت فوق في أول التست — إعادة تعريفها هنا `invalid redeclaration`،
        // وده اللي وقع في بناء Codemagic على 7150b70 وأوقف كل التستات.)
        let footer = app.descendants(matching: .any)["day.footer"].firstMatch
        // **القياس على الصف مش على الحاوية.** `day.balance` قسم كامل (العنوان + الكارت) وإطاره
        // بيعدّي حافة التايل شرعيًا — نصّه ظاهر ونصّه تحت الطيّة — فقياسه هنا بيدي أحمر كاذب
        // والعلاج مش تخفيف الشرط، العلاج إن اللي يتقاس هو **آخر صف في تفاصيل الميزان**:
        // `day.balanceLast`. ده الصف اللي بيتقص فعلاً في لقطة ١٨.
        let balanceLast = app.descendants(matching: .any)["day.balanceLast"].firstMatch
        let meal = app.descendants(matching: .any)["day.mealCard"].firstMatch
        if list.exists && footer.exists {
            print("CLOSING-GUARD edges listMaxY=\(list.frame.maxY) footerTop=\(footer.frame.minY) "
                  + "balanceLastMaxY=\(balanceLast.exists ? balanceLast.frame.maxY : -1) "
                  + "mealCard=\(meal.exists ? meal.frame : CGRect.null) window=\(window)")
            // (شرط `list.frame.maxY ≤ footer.minY` اتشال: إطار الليست = النافذة، فمستحيل يعدّي.
            // اللي بيفصل «سكرول» عن «حجز» هو عبور الصفوف نفسها — اللي تحته.)
            // آخر صف ميزان: بدايته فوق الحافة ونهايته تحتها = مقطوع. اللي تحتها خالص = تحت الطيّة.
            if balanceLast.exists, balanceLast.frame.minY < footer.frame.minY - 0.5,
               balanceLast.frame.maxY > footer.frame.minY + 0.5 {
                XCTFail("آخر صف ميزان بيعدّي حد التايل: balanceLast=\(balanceLast.frame) footerTop=\(footer.frame.minY)")
            }
            if meal.exists && meal.frame.minY < footer.frame.minY - 0.5
                && meal.frame.maxY > footer.frame.minY + 0.5 {
                XCTFail("كارت الفطار بيعدّي حد التايل: meal=\(meal.frame) footerTop=\(footer.frame.minY)")
            }
        } else {
            print("CLOSING-GUARD edges missing list=\(list.exists) footer=\(footer.exists)")
        }
        // (سطر الملاحظة نفسه اتشال من التايل والكيبورد مفتوح — شرط وجوده ≤ «تم» بقى مش منطبق،
        // واللي بيمسك مكانه: الخانة وسطر العجز والزرار كاملين فوق «تم» — الشروط اللي تحت.)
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
        print("CLOSING-GUARD keyboard-back list=\(list.frame) barTop=\(barTop()) footer=\(footer.frame)")
        // **قياس محتوى، مش حاوية.** إطار الـList هو نافذة الشاشة (list.maxY = ٨٤٤)، فالشرط عليه
        // مستحيل بالبنية — نفس اللي كان بيحمّر test03 من غير عيب. اللي بيتقاس حافة التايل:
        // آخر باند في الشاشة، ولازم يرجع يقف فوق الشريط العايم بعد ما الكيبورد نزل.
        XCTAssertTrue(footer.exists, "تايل التقفيل مش في الشجرة بعد ما الكيبورد نزل")
        if footer.exists {
            XCTAssertLessThanOrEqual(footer.frame.maxY, barTop() + 0.5,
                                     "التايل نازل تحت الشريط بعد ما الكيبورد نزل: footer=\(footer.frame) barTop=\(barTop())")
        }
    }

    // MARK: - أدوات المصفوفة

    /// عنصر بمعرّفه.
    private func el(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func keyboardUp(_ app: XCUIApplication, _ tries: Int) -> Bool {
        var n = 0
        while app.keyboards.count == 0 && n < tries { Thread.sleep(forTimeInterval: 0.15); n += 1 }
        return app.keyboards.count > 0
    }

    private func keyboardDown(_ app: XCUIApplication, _ tries: Int) -> Bool {
        var n = 0
        while app.keyboards.count > 0 && n < tries { Thread.sleep(forTimeInterval: 0.15); n += 1 }
        return app.keyboards.count == 0
    }

    /// **البذرة المسمّاة.** `SUFRA_DEMO_SHORT_COUNT=6900` بتحط في المستند يوم مقفول بعدّ ٦٩٠٠
    /// مقابل متوقع ٧١١٤ — يعني **عجز ٢١٤ موجود قبل ما التست يلمس أي خانة**. التست بيكتب نفس الرقم
    /// في خانة العدّ ويتحقق إنه مكتوب، فالبلوك مفتوح في الست خلايا والعدّ اللي على الشاشة مكتوب
    /// ومقروء مش مفترض.
    private func shortCountApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_SHORT_COUNT"] = "6900"
        return app
    }

    // MARK: - المصفوفة

    /// بند #kuofqx (المرجع الحاكم): قصّ التقفيل بيتقاس بمصفوفة ١٢ خلية — ٣٩٠/٣٩٣ × كيبورد
    /// مفتوح/مقفول × أول/وسط/آخر الليست. الست خلايا بتاعت **٣٩٠** هنا، والست بتاعت ٣٩٣ عند
    /// الناظر على Revyl: الران ده ٣٩٠ / iOS 26.2 ومابيدّعيش إنه قاسهم.
    ///
    /// حكم المفتش #bkafdw: الشرط هندسي وعلى **المحتوى** مش على الحاوية. الحاوية لوحدها
    /// (`list.maxY` مقابل `barTop`) بتعدّي والمحتوى جواها مقطوع — فالحاوية هنا دليل مساند،
    /// والحكم على تلات حاجات في كل خلية:
    /// (أ) المرساة كاملة جوه نافذة الليست: فوق حافة `day.footer`، وفوق الكيبورد لو مفتوح،
    ///     بهامش أمان رقمي،
    /// (ب) آخر صف في الليست كامل فوق حافة الفوتر عند آخر الليست (لقطة ١٨)،
    /// (ج) محتوى التايل نفسه — الخانة والرقم المكتوب وسطر العجز وزر التحديث — كامل فوق الكيبورد
    ///     (لقطة ٠٤).
    func test04_TheDayCloseListHasNoClippedContentInTheSix390Cells() throws {
        let app = shortCountApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        let tile = app.buttons["home.dayclose"].firstMatch
        guard tile.waitForExistence(timeout: 30) else { XCTFail("«تقفيل اليوم» مش على الرئيسية"); return }
        tile.tap()
        guard app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                .waitForExistence(timeout: 60) else { XCTFail("شاشة تقفيل اليوم مافتحتش"); return }

        let window = app.windows.firstMatch.frame
        let list = app.collectionViews.firstMatch
        guard list.waitForExistence(timeout: 30) else { XCTFail("قايمة التقفيل مش في الشجرة"); return }
        let footer = el(app, "day.footer")
        guard footer.waitForExistence(timeout: 30) else { XCTFail("تايل التقفيل مش في الشجرة"); return }
        let mealCard = el(app, "day.mealCard")
        let balanceLast = el(app, "day.balanceLast")
        let closedRow = el(app, "day.closedRow")
        let count = app.textFields["day.count"].firstMatch
        guard count.waitForExistence(timeout: 30) else { XCTFail("خانة العدّ مش في الشجرة"); return }

        // هامش الأمان الرقمي: ٨ نقط. أي عنصر «ظاهر» لازم يبقى بعيد عن حافة الفوتر ٨ نقط على الأقل،
        // عشان «ملزوق في الحافة» ما يعدّيش على إنه كامل.
        let margin: CGFloat = 8

        /// **عرض النافذة الحقيقي على كل سطر خلية.** اسم الخلية (`390-closed-top` …) ثابت زي ما هو
        /// ومابيتغيّرش — الاسم بيقول الخلية، والرقم المقيس جنبه بيقول الران اشتغل على عرض كام.
        /// اتضاف بعد #531: الران طبع «390» في اسم الخلية وهو شغال على iPhone 16 (٣٩٣)، والاسم
        /// لوحده مابقاش دليل.
        let cellWidth = window.width

        func keyboardTop() -> CGFloat {
            app.keyboards.count > 0 ? app.keyboards.firstMatch.frame.minY : window.maxY
        }
        /// أعلى الشريط العايم من تابّاته الخمسة؛ وهو مفتوح الكيبورد الشريط بيتشال فالحافة آخر الشاشة.
        func barTop() -> CGFloat {
            var top = CGFloat.greatestFiniteMagnitude
            for id in ["tab.الرئيسية", "tab.المشتريات", "tab.الوجبات", "tab.المخزون", "tab.المزيد"] {
                let b = app.buttons[id].firstMatch
                if b.exists { top = min(top, b.frame.minY) }
            }
            return top == .greatestFiniteMagnitude ? window.maxY : top
        }
        /// نافذة الليست الظاهرة: من **آخر الـnavigation bar** لحد التايل (أو الكيبورد لو مفتوح وأقرب).
        ///
        /// الحد الأعلى مش `list.frame.minY`: إطار الـ`List` في XCUITest هو **نافذة الشاشة كلها**
        /// (قياس #523: `list.maxY = 844.0` في الست خلايا، والـwindow كمان 844)، فأول القايمة = ٠.
        /// ولو خدنا الحد الأعلى صفر، السحب بيبدأ عند y≈36 — جوّه الـnav bar — والقايمة مابيتحركش
        /// (open-top: `closedRow` فضل على 310 جوّه التايل، وكارت الفطار ماظهرش خالص).
        func band() -> (top: CGFloat, bottom: CGFloat) { app.bandWindow(list, footer) }

        /// السحب بنقطتين محدّدتين **جوّه النافذة**: `list.swipeUp()` بتبدأ عند ٧٥٪ من إطار
        /// القايمة، والفوتر الثابت واقف هناك، فالسحبة بتقع عليه (ده سبب تغيير P6RowEffects
        /// وSufraShotsTests في 5602abc). والنقط هنا محسوبة من النافذة الظاهرة مش من إطار القايمة.
        func point(_ y: CGFloat) -> XCUICoordinate { app.bandPoint(y, window: window) }
        /// سحب بمسافة دنيا ٦٠ نقطة جوه النافذة: والكيبورد مفتوح النافذة بتبقى ~٦٥ نقطة (التايل
        /// لوحده ٣٢٩ + الكيبورد ٢٩١ من ٨٤٤)، فسحب بنسبة من الارتفاع كان بيطلع ١٥ نقطة ومابيحركش.
        func drag(_ towardTop: Bool) {
            app.bandDrag(list, footer, towardTop: towardTop, window: window)
        }
        func scrollDown() { drag(true) }    // المحتوى يطلع: نشوف اللي تحت
        func scrollUp() { drag(false) }     // المحتوى ينزل: نشوف اللي فوق

        /// **خريطة العناصر للخلية** — كل معرّف `day.*` في الشجرة بإطاره.
        func elementMap(_ tag: String) {
            let b = band()
            print("CLOSING-GUARD map[\(tag)] width=\(cellWidth) window=\(window) list=\(list.frame) footer=\(footer.frame) "
                  + "bandTop=\(b.top) bandBottom=\(b.bottom) barTop=\(barTop()) keyboardTop=\(keyboardTop()) "
                  + "keyboards=\(app.keyboards.count)")
            let ids = ["day.mealCard", "day.registerMeal", "day.cash", "day.balance", "day.balanceLast",
                       "day.balanced", "day.gap", "day.net", "day.closedRow", "day.closedSummary",
                       "day.deficit", "day.splitEven", "day.splitMays", "day.count", "day.countHint",
                       "day.close", "day.footer"]
            for id in ids {
                let e = el(app, id)
                if e.exists {
                    print("CLOSING-GUARD map[\(tag)] width=\(cellWidth) \(id) frame=\(e.frame) hittable=\(e.isHittable)")
                }
            }
        }

        /// الأرقام اللي الناظر طلبها بالاسم (#kuofqx بند ٧) في كل خلية.
        func numbers(_ tag: String) {
            print("CLOSING-GUARD numbers[\(tag)] width=\(cellWidth) listMaxY=\(list.frame.maxY) barTop=\(barTop()) "
                  + "balanceLastMaxY=\(balanceLast.exists ? balanceLast.frame.maxY : -1) "
                  + "footerTop=\(footer.frame.minY) keyboardTop=\(keyboardTop())")
        }

        /// **إطار الـList في XCUITest هو نافذة الشاشة، مش المنطقة الظاهرة** — قياس #523:
        /// `list.maxY = 844.0` في الست خلايا (والـwindow كمان 844، و`list.minY = 0`). فأي شرط
        /// على `list.maxY` مستحيل بالبنية، ومش عيب شاشة. الحد الظاهر بيتقاس على **المحتوى**:
        /// `footerEdgeRule` (مفيش صف بيعدّي الحافة) و`gapRule` (آخر محتوى عند الحافة) والمراسي.
        /// السطر ده بيسجّل الرقم كدليل بس — والشرط فضل على المحتوى.
        func containerEvidence(_ tag: String) {
            print("CLOSING-GUARD container[\(tag)] width=\(cellWidth) list=\(list.frame) footerTop=\(footer.frame.minY) "
                  + "keyboardTop=\(keyboardTop()) window=\(window) — إطار الليست = النافذة، دليل مش شرط")
        }

        /// **حافة الفوتر بتتقاس على `day.balanceLast` وحده** (ثغرة ٢ في #kuofqx + حكم المفتش
        /// #bkafdw): آخر صف في تفاصيل الميزان هو اللي بيتقص فعلًا في لقطة ١٨. الحالة الوسطى بس
        /// هي الفشل — بدايته فوق الحافة ونهايته تحتها؛ اللي كله تحت الحافة (minY ≥ الحافة) ده
        /// تحت الطيّة مش فشل.
        ///
        /// `day.balance` (القسم كامل) **مش داخل أي شرط هنا** — إطاره بيعدّي الحافة شرعيًا، وقياسه
        /// بيدي أحمر كاذب، والعلاج مش تخفيف الشرط. هو بيظهر في الخريطة (`map`) كدليل بصري بس.
        /// ونفس القاعدة للكيبورد: عنصر جوه إطار الليست وبيعدّي حافته = مغطّى.
        func footerEdgeRule(_ tag: String) {
            let b = band()
            let kt = keyboardTop()
            guard balanceLast.exists else { return }   // مش في الشجرة = تحت/فوق الطيّة
            let f = balanceLast.frame
            if f.minY >= b.bottom - 0.5 { return }     // تحت الطيّة
            XCTAssertLessThanOrEqual(f.maxY, b.bottom + 0.5,
                                     "آخر صف ميزان بيعدّي حافة الفوتر [\(tag)]: \(f) bottom=\(b.bottom) list=\(list.frame)")
            if app.keyboards.count > 0, f.minY < kt - 0.5, f.maxY > kt + 0.5,
               f.maxY <= list.frame.maxY + 0.5 {
                XCTFail("آخر صف ميزان جوه الليست وبيعدّي حافة الكيبورد [\(tag)]: \(f) keyboardTop=\(kt)")
            }
        }

        /// **الفجوة بين الليست والتايل ≈ ٠، بتسامح نقطة واحدة** — شرط المعاون على `5602abc`،
        /// ومعاه شرط عدم العبور، **الاتنين مع بعض مش واحد بدل التاني**:
        ///   لقطة ١٨ (كيبورد مقفول): الليست بتخلص ٣٨٠ والتايل بيبدأ ٤٨٣ → فجوة **+١٠٤**،
        ///   يعني مساحة محجوزة فاضية تحت آخر كارت.
        ///   لقطة ٠٤ (كيبورد مفتوح): الليست بتعدّي تحت التايل والكيبورد → فجوة **سالبة**.
        /// الاتنين غلط: الليست لازم تنتهي **عند** حافة التايل بالظبط، فالفجوة ≈ ٠.
        func gapRule(_ tag: String) {
            // **الفجوة على آخر محتوى، مش على إطار الليست** (توصية الناظر): إطار الـList في
            // XCUITest هو نافذة الشاشة (list.maxY = 844.0 في الست خلايا — قياس #523)، فالشرط عليه
            // مستحيل بالبنية. آخر محتوى في الليست هو day.closedRow، والفجوة = footerTop - closedRow.maxY،
            // والشرط ما اتغيّرش: ≈ ٠ بتسامح نقطة واحدة.
            //
            // **وفي خليتي «آخر الليست» بس** (حكم #524): `closedRow` هو «آخر محتوى» بس لما الليست
            // تكون في آخرها. في خلية الوسط هو صف في النص، والفجوة بتطلع −٥٤٥٫٦٧ و−٣٦٠٫٦٧ — رقم
            // بلا معنى، والفشل عليه كان ضوضاء مش عيب.
            guard tag.hasSuffix("-bottom") else { return }
            guard closedRow.exists else {
                print("CLOSING-GUARD gap[\(tag)] width=\(cellWidth) SKIP — day.closedRow مش في الشجرة")
                return
            }
            // **الحد الفاصل بين المحتوى والتايل هو حافة الكارت، مش حافة آخر سطر جواه.** الرقم اللي
            // طلع في #524 (٣٩٫٣٣) هو المسافة من آخر سطر لحافة الكارت — حشو الكارت نفسه، وهو جزء من
            // المحتوى مش فراغ تحته. الحافة اللي المفروض تلمس التايل هي `day.closedCard`.
            let card = el(app, "day.closedCard")
            // **الكارت لازم يكون في الشجرة.** غيابه مش حالة نتجاوزها بالرجوع لحافة الصف:
            // حافة الكارت هي الحد اللي بيلمس التايل، ولو مش مقيسة الفجوة مش مقيسة. الشرط
            // بيسقط باسمه بدل ما يعدّي على رقم تاني (طلب طاهر، آخر تعديل).
            XCTAssertTrue(card.exists,
                          "day.closedCard مش في الشجرة — الفجوة بين آخر محتوى والتايل مابتتقاسش [\(tag)]")
            let rowGap = footer.frame.minY - closedRow.frame.maxY
            let gap = card.exists ? footer.frame.minY - card.frame.maxY : rowGap
            print("CLOSING-GUARD gap[\(tag)] width=\(cellWidth) footerTop=\(footer.frame.minY) closedRowMaxY=\(closedRow.frame.maxY) "
                  + "rowGap=\(rowGap) closedCardMaxY=\(card.exists ? String(describing: card.frame.maxY) : "—") "
                  + "gap=\(gap) listMaxY=\(list.frame.maxY) keyboardTop=\(keyboardTop())")
            // **تسامح ٥ نقاط، مش نقطة.** `kitRow()` بيحط حشو أسفل ٥ نقاط على كل صف
            // (`listRowInsets(bottom: 5)` في Components.swift:751)، فحافة الكارت بتقف ٥ نقاط
            // فوق حافة الصف. الفجوة الحقيقية اللي بنرفضها هي الفراغ الزيادة (١٠٤ في لقطة ١٨)،
            // مش الحشو اللي التصميم بيحطه بنفسه.
            // **مدى غير متماثل: −٠٫٥ … ٦، من غير `accuracy`.** الحد الأدنى بيمنع التراكب (المحتوى
            // بيدخل تحت التايل)، والأعلى ٦ بيسمح بحشو الصف ٥ نقاط (`kitRow()`'s
            // `listRowInsets(bottom: 5)`) ونقطة قياس. أي فراغ أكبر من كده (١٠٤ في لقطة ١٨) بيسقط.
            XCTAssertTrue(gap >= -0.5 && gap <= 6,
                           "فجوة آخر محتوى بره المدى −٠٫٥…٦ [\(tag)]: footerTop=\(footer.frame.minY) "
                           + "closedCardMaxY=\(card.exists ? String(describing: card.frame.maxY) : "—") "
                           + "closedRowMaxY=\(closedRow.frame.maxY) gap=\(gap) rowGap=\(rowGap)")
        }

        /// الخلية: المرساة كاملة جوه النافذة بهامش.
        func cell(_ tag: String, anchor: XCUIElement, label: String) {
            elementMap(tag)
            footerEdgeRule(tag)
            containerEvidence(tag)
            gapRule(tag)
            numbers(tag)
            guard anchor.exists else { XCTFail("مرساة [\(tag)] (\(label)) مش في الشجرة"); return }
            let b = band()
            let f = anchor.frame
            print("CLOSING-GUARD cell[\(tag)] width=\(cellWidth) anchor=\(label) frame=\(f) "
                  + "band=(\(b.top),\(b.bottom)) margin=\(margin)")
            XCTAssertGreaterThanOrEqual(f.minY, b.top + margin,
                                        "المرساة طالعة فوق نافذة الليست [\(tag)]: \(label)=\(f) band=\(b)")
            XCTAssertLessThanOrEqual(f.maxY, b.bottom - margin,
                                     "المرساة نازلة تحت حافة الفوتر [\(tag)]: \(label)=\(f) bottom=\(b.bottom)")
        }

        /// **سحب صغير (٣٠ نقطة) بدل سحبة كبيرة.** السحبة الكبيرة بتعدّي الهدف والقايمة بتتأرجح
        /// حواليه (قياس #524: الوسط وقف على ٣٨٨٫٧ مقفول و٩٠ مفتوح — الاتنين بره النافذة). السحب
        /// البطيء القصير بيمشي خطوة خطوة والشرط بيوقفها في مكانها.
        func nudge(_ towardTop: Bool, points: CGFloat = 30) {
            let b = band()
            let mid = (b.top + b.bottom) / 2
            let from = towardTop ? mid + points / 2 : mid - points / 2
            let to = towardTop ? mid - points / 2 : mid + points / 2
            point(min(b.bottom - 2, max(b.top + 2, from)))
                .press(forDuration: 0.12, thenDragTo: point(min(b.bottom - 2, max(b.top + 2, to))),
                       withVelocity: .slow, thenHoldForDuration: 0.12)
            Thread.sleep(forTimeInterval: 0.25)
        }

        /// تودّي عنصر جوه النافذة بالهامش، وترجّع نجحت ولا لأ. لو مش في الشجرة (قايمة كسولة)
        /// بتسحب لتحت لحد ما يظهر — مش بترجع فشل من أول محاولة.
        @discardableResult
        func bringIntoBand(_ e: XCUIElement, label: String, tries: Int = 60) -> Bool {
            for _ in 0..<tries {
                if e.exists {
                    let b = band(); let f = e.frame
                    if f.minY >= b.top + margin && f.maxY <= b.bottom - margin { return true }
                    nudge(f.maxY > b.bottom - margin)
                } else {
                    nudge(true)
                }
            }
            let b = band()
            let f = e.exists ? e.frame : CGRect.null
            let ok = e.exists && f.minY >= b.top + margin && f.maxY <= b.bottom - margin
            print("CLOSING-GUARD bring[\(label)] width=\(cellWidth) ok=\(ok) frame=\(f) band=\(b)")
            return ok
        }

        /// **مرساة الوصول** لأول الليست: أعلى عنصر موجود في الشجرة. الثبات مرتين ورا بعض =
        /// وقفنا عند الأول. المرساة مش `swipeUp()`: السحبة على العنصر بتبدأ عند ٧٥٪ من إطاره
        /// والفوتر الثابت واقف هناك، فبتقع عليه (5602abc) — والنقط هنا جوه النافذة.
        func topProbe() -> CGFloat? {
            var best: CGFloat?
            for id in ["day.mealCard", "day.cash", "day.balance", "day.balanceLast", "day.closedRow"] {
                let e = el(app, id)
                if e.exists { best = min(best ?? .greatestFiniteMagnitude, e.frame.minY) }
            }
            return best
        }
        func toTop() {
            var last = CGFloat.greatestFiniteMagnitude
            var still = 0
            for _ in 0..<25 {
                if let y = topProbe() {
                    if abs(y - last) < 0.5 { still += 1; if still >= 2 { break } } else { still = 0 }
                    last = y
                }
                scrollUp()
                Thread.sleep(forTimeInterval: 0.35)
            }
            Thread.sleep(forTimeInterval: 0.4)
        }

        /// **مرساة الوصول** لآخر الليست: أوطى عنصر موجود في الشجرة. مابنقفش على «٦ سحبات»
        /// ومابنفترضش إن آخر صف في الشجرة من الأول (قايمة كسولة) — بنقف لما الرقم يثبت.
        func bottomProbe() -> CGFloat? {
            var best: CGFloat?
            for id in ["day.closedRow", "day.balanceLast", "day.net", "day.mealCard"] {
                let e = el(app, id)
                if e.exists { best = max(best ?? -.greatestFiniteMagnitude, e.frame.maxY) }
            }
            return best
        }
        func toEnd() {
            var last = CGFloat.greatestFiniteMagnitude
            var still = 0
            for _ in 0..<30 {
                if let y = bottomProbe() {
                    if abs(y - last) < 0.5 { still += 1; if still >= 2 { break } } else { still = 0 }
                    last = y
                }
                scrollDown()
                Thread.sleep(forTimeInterval: 0.35)
            }
            Thread.sleep(forTimeInterval: 0.4)
        }

        // ===== التحضير: العدّ المكتوب =====
        // العدّ بيتكتب مرة واحدة قبل الست خلايا: البلوك بيفضل مفتوح بعدها، فالتايل في أطول حالاته
        // في كل خلية — ده أسوأ حالة، وهي اللي بنقيس عليها.
        count.tap()
        guard keyboardUp(app, 40) else { XCTFail("الكيبورد مافتحش على خانة العدّ"); return }
        count.typeText("6900")
        let typed = (count.value as? String) ?? ""
        XCTAssertTrue(typed.contains("6900") || typed.contains("6,900"),
                      "الخانة مفيهاش الرقم اللي اتكتب: «\(typed)»")
        if app.buttons["day.countDone"].exists && app.buttons["day.countDone"].isHittable {
            app.buttons["day.countDone"].tap()
        }
        XCTAssertTrue(keyboardDown(app, 40), "الكيبورد مانزلش بزرار «تم»")
        let deficit = el(app, "day.deficit")
        XCTAssertTrue(deficit.waitForExistence(timeout: 25),
                      "سطر العجز ماظهرش بعد كتابة عدّ أقل من الدرج (البذرة ٦٩٠٠ والمتوقع ٧١١٤)")
        print("CLOSING-GUARD seed=SUFRA_DEMO_SHORT_COUNT=6900 typed=\"\(typed)\" "
              + "deficit=\"\(deficit.exists ? deficit.label : "-")\"")

        // ===== إثبات الدوسة: قبل/بعد =====
        // الكارت لازم يبقى في الشجرة: غيابه فشل مش تخطي (القياس بالصمت ممنوع).
        toTop()
        let mealButton = app.buttons["day.registerMeal"].firstMatch
        guard mealButton.waitForExistence(timeout: 20) else {
            XCTFail("كارت تنبيه الفطار أو زر «سجّل فطار» مش في الشجرة — الدوسة ماتقاستش")
            return
        }
        let formBefore = app.textFields["meal.name"].firstMatch.exists
        XCTAssertFalse(formBefore, "فورم الوجبة مفتوح قبل الدوسة — «قبل» مش قبل")
        XCTAssertTrue(mealButton.isHittable, "زر «سجّل فطار» مش بيتلمس: \(mealButton.frame)")
        mealButton.tap()
        let opened = app.textFields["meal.name"].firstMatch.waitForExistence(timeout: 25)
        print("MEAL-TAP opened=\(opened) before=\(formBefore) button=\(mealButton.frame)")
        XCTAssertTrue(opened, "«سجّل فطار» اتداس والفورم مافتحش — الزرار بيبان ومابيدوسش")
        if opened {
            snap(app, "closing-meal-form")
            if app.buttons["إلغاء"].firstMatch.exists {
                app.buttons["إلغاء"].firstMatch.tap()
            } else if app.navigationBars.buttons.firstMatch.exists {
                app.navigationBars.buttons.firstMatch.tap()
            }
            Thread.sleep(forTimeInterval: 1.2)
        }

        // ===== الخلايا الست (٣٩٠) =====
        // (١) كيبورد مقفول
        XCTAssertEqual(app.keyboards.count, 0, "الكيبورد مفتوح ودهاش خلايا المقفول")
        toTop()
        snap(app, "closing-list-top")
        cell("390-closed-top", anchor: mealCard, label: "day.mealCard")

        XCTAssertTrue(bringIntoBand(balanceLast, label: "day.balanceLast/closed-middle"),
                      "آخر صف ميزان ماتجابش جوه النافذة — خلية الوسط ماتقاستش")
        snap(app, "closing-list-middle")
        cell("390-closed-middle", anchor: balanceLast, label: "day.balanceLast")

        toEnd()
        snap(app, "closing-list-bottom")
        cell("390-closed-bottom", anchor: closedRow, label: "day.closedRow")
        // (ب) **آخر المحتوى لازم يوصل فوق حافة الفوتر** — الشرط اللي كان ناقص (ثغرة ١ في #kuofqx).
        // لقطة ١٨ هي دي بالظبط: آخر صفوف تفاصيل الميزان مقصوصة تحت الفوتر. الشرط على آخر صف في
        // الليست (اللي بيقع تحت الفوتر لو السحب ماوصلش للآخر) وعلى آخر صف ميزان.
        XCTAssertLessThanOrEqual(closedRow.frame.maxY, footer.frame.minY - margin,
                                 "آخر صف في الليست نازل تحت حافة الفوتر: \(closedRow.frame) footerTop=\(footer.frame.minY)")
        if balanceLast.exists {
            XCTAssertLessThanOrEqual(balanceLast.frame.maxY, footer.frame.minY - margin,
                                     "آخر صف ميزان نازل تحت حافة الفوتر عند آخر الليست: "
                                     + "\(balanceLast.frame) footerTop=\(footer.frame.minY)")
        }

        // (٢) كيبورد مفتوح
        count.tap()
        guard keyboardUp(app, 40) else { XCTFail("الكيبورد مافتحش في خلايا المفتوح — الخلايا التلاتة ماتقاستش"); return }
        XCTAssertGreaterThan(app.keyboards.count, 0, "الكيبورد مافتحش (الخلايا المفتوحة هتقيس المقفول)")
        // (ج) محتوى التايل كامل فوق الكيبورد: الخانة والرقم وسطر العجز وزر التحديث.
        let kt = keyboardTop()
        // سطر الملاحظة بيتشال والكيبورد مفتوح (التايل بيتقصّر عشان المحتوى يلاقي مكان)،
        // فغيابه هنا هو السلوك الصح ووجوده هو الفشل.
        XCTAssertFalse(el(app, "day.countHint").exists,
                       "سطر الملاحظة لسه ظاهر والكيبورد مفتوح — التايل ماقصّرش")
        for id in ["day.count", "day.deficit", "day.close"] {
            let e = el(app, id)
            guard e.exists else { XCTFail("\(id) مش في الشجرة والكيبورد مفتوح"); continue }
            XCTAssertLessThanOrEqual(e.frame.maxY, kt - margin,
                                     "\(id) نازل تحت الكيبورد: \(e.frame) keyboardTop=\(kt)")
        }
        XCTAssertLessThanOrEqual(footer.frame.maxY, kt + 0.5,
                                 "التايل مش فوق الكيبورد: \(footer.frame) keyboardTop=\(kt)")

        toTop()
        snap(app, "closing-list-top-keyboard")
        cell("390-open-top", anchor: mealCard, label: "day.mealCard")

        XCTAssertTrue(bringIntoBand(balanceLast, label: "day.balanceLast/open-middle"),
                      "آخر صف ميزان ماتجابش جوه النافذة والكيبورد مفتوح — خلية الوسط ماتقاستش")
        snap(app, "closing-list-middle-keyboard")
        cell("390-open-middle", anchor: balanceLast, label: "day.balanceLast")

        toEnd()
        snap(app, "closing-list-bottom-keyboard")
        cell("390-open-bottom", anchor: closedRow, label: "day.closedRow")
        XCTAssertLessThanOrEqual(closedRow.frame.maxY, footer.frame.minY - margin,
                                 "آخر صف في الليست نازل تحت حافة الفوتر والكيبورد مفتوح: "
                                 + "\(closedRow.frame) footerTop=\(footer.frame.minY)")
        if balanceLast.exists {
            XCTAssertLessThanOrEqual(balanceLast.frame.maxY, footer.frame.minY - margin,
                                     "آخر صف ميزان نازل تحت حافة الفوتر والكيبورد مفتوح: "
                                     + "\(balanceLast.frame) footerTop=\(footer.frame.minY)")
        }

        // **العرض من النافذة نفسها، مش مكتوب بالإيد.** السطر ده كان بيقول «six 390 cells» وهو
        // ثابت، وفي ران #531 طبع نفس الكلام وهو شغال على iPhone 16 (٣٩٣) — وصف غلط للران.
        let width = Int(window.width.rounded())
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        print("CLOSING-GUARD matrix done: six cells on a \(width)pt window · \(os) · "
              + (abs(window.width - 390) < 1
                 ? "390 — the six-cell matrix these numbers belong to."
                 : "NOT 390 — these numbers are NOT the 390 matrix; the 390 numbers are the iPhone 16e run."))
    }

    /// **جيران MealNudge** (#kuofqx بند ٥): `8d4b84b` غيّر زرار `MealNudge` من `.plain` لـ`.borderless`
    /// في المكوّن نفسه، فهو بيخص تلات شاشات: الرئيسية (`home.registerMeal`)، الوجبات (`meal.nudge`)،
    /// والتقفيل (`day.registerMeal`). الدوسة بتتقاس في التلاتة بأثر قبل/بعد: الفورم مابيبقاش موجود
    /// قبل الدوسة، وبيبقى موجود بعدها.
    func test05_TheMealButtonTapsOnTheHomeMealsAndDayCloseScreens() throws {
        let app = demoApp()
        app.launchEnvironment["SUFRA_DEMO_OPEN_DAY"] = "1"
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode"); return
        }
        let form = app.textFields["meal.name"].firstMatch

        func closeForm() {
            if app.buttons["إلغاء"].firstMatch.exists {
                app.buttons["إلغاء"].firstMatch.tap()
            } else if app.navigationBars.buttons.firstMatch.exists {
                app.navigationBars.buttons.firstMatch.tap()
            }
            Thread.sleep(forTimeInterval: 1.2)
        }

        func prove(_ name: String, _ id: String) {
            let button = app.buttons[id].firstMatch
            guard button.waitForExistence(timeout: 30) else {
                XCTFail("زرار «سجّل فطار» مش في الشجرة على \(name) (\(id)) — الجار مكسور")
                return
            }
            let before = form.exists
            print("MEAL-NEIGHBOUR \(name) id=\(id) before=\(before) frame=\(button.frame) hittable=\(button.isHittable)")
            XCTAssertFalse(before, "فورم الوجبة مفتوح قبل الدوسة على \(name)")
            XCTAssertTrue(button.isHittable, "الزرار مش بيتلمس على \(name): \(button.frame)")
            button.tap()
            let opened = form.waitForExistence(timeout: 25)
            print("MEAL-NEIGHBOUR \(name) opened=\(opened)")
            XCTAssertTrue(opened, "«سجّل فطار» على \(name) اتداس والفورم مافتحش")
            if opened { closeForm() }
        }

        // ١) الرئيسية
        prove("الرئيسية", "home.registerMeal")

        // ٢) الوجبات
        let mealsTab = app.buttons["tab.الوجبات"].firstMatch
        guard mealsTab.waitForExistence(timeout: 20) else { XCTFail("تاب الوجبات مش في الشريط"); return }
        mealsTab.tap()
        Thread.sleep(forTimeInterval: 1.5)
        prove("الوجبات", "meal.nudge")

        // ٣) التقفيل
        let homeTab = app.buttons["tab.الرئيسية"].firstMatch
        guard homeTab.waitForExistence(timeout: 20) else { XCTFail("تاب الرئيسية مش في الشريط"); return }
        homeTab.tap()
        Thread.sleep(forTimeInterval: 1.5)
        let tile = app.buttons["home.dayclose"].firstMatch
        guard tile.waitForExistence(timeout: 30) else { XCTFail("«تقفيل اليوم» مش على الرئيسية"); return }
        tile.tap()
        guard app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                .waitForExistence(timeout: 60) else { XCTFail("شاشة تقفيل اليوم مافتحتش"); return }
        prove("التقفيل", "day.registerMeal")
    }
}
