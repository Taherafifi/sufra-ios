import XCTest

/// Walks every screen in demo mode and attaches a real screenshot of it. No
/// account, no network: the app seeds its own sample battalion (DemoData).
/// The build exports these attachments as the PNGs that go to the user.
final class SufraShotsTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = true
        ShotLedger.shared.reset()
    }

    /// Every screen this run claims to photograph and could not. The suite's own name is the claim,
    /// so a miss is a failure, not a line in the log: build 17 came out with eleven pictures and a
    /// green test, and the review gate took it (item 254).
    private var missed: [String] = []

    private func miss(_ why: String) {
        print("SHOT-MISS: " + why)
        missed.append(why)
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        // صورة بنفس بايتات صورة قبلها مش دليل: اسمها بيقول حالة، واللي فيها حالة تانية — يعني
        // اللقطة اتاخدت قبل ما الشاشة توصل. `distinctShot` بيسحب سحبة ويعيد لو الحالة كانت ظاهرة
        // أصلًا (٠٥-balance = ٠٣-today)، ولو فضلت تكرار بترجع nil واللقطة دي بتبقى miss.
        guard let screen = app.distinctShot(name) else {
            print("SHOT-DUP: \(name) — نسخة من صورة قبلها حتى بعد سحب، مش هتتعلّق")
            miss("الصورة «\(name)» طلعت نسخة بايت-ببايت من صورة قبلها")
            return
        }
        let attachment = XCTAttachment(screenshot: screen)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: \(name)")
        print("SHOT-HASH: \(name) \(screen.shotHash)")
    }

    private func app(demo: Bool, role: String = "owner") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        if demo {
            app.launchEnvironment["SUFRA_DEMO"] = "1"
            app.launchEnvironment["SUFRA_DEMO_ROLE"] = role
        }
        return app
    }

    private func waitFor(_ element: XCUIElement, _ seconds: TimeInterval = 60) -> Bool {
        element.waitForExistence(timeout: seconds)
    }

    /// Scrolls until the element can actually be tapped, so a screenshot never
    /// depends on where a row happens to fall.
    ///
    /// **قرار: `app.swipeUp()` بتفضل هنا، ومش بتتحوّل لـ`bandDrag`.** الدالة دي بتتنقل بين
    /// الرئيسية والمزيد والشاشات الداخلية، ومفيش فيهم تايل ثابت: السحبة على التطبيق بتبدأ عند
    /// ٧٥٪ من النافذة (~٦٣٣ من ٨٤٤) — فوق الشريط العايم اللي بيبدأ ٧٤٣ — فالشرط اللي كسر
    /// شاشة التقفيل (#510) مش موجود هنا. تحويلها كان هيغيّر سلوكها على كل الشاشات دي عشان عيب
    /// مش فيها؛ وشاشة التقفيل مالهاش علاقة بيها لأن صورها بتوصل بـ`scroll(_:to:)` المشتركة.
    @discardableResult
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, tries: Int = 8) -> Bool {
        for _ in 0..<tries {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
            sleep(1)
        }
        return element.exists && element.isHittable
    }

    /// A wait on the screen's own state: it returns the moment the condition holds. The old loops
    /// slept a second between swipes and counted the swipes, not the page.
    private func until(_ seconds: TimeInterval = 20, _ condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if condition() { return true }
            Thread.sleep(forTimeInterval: 0.15)
        }
        return condition()
    }

    /// الصفحة نفسها. `app.swipeUp()` في نص الشاشة والكيبورد مفتوح بتقع على لوحة الأرقام، فالصفحة
    /// مابيتحركش سطر — وده اللي خلّى ٠٥ تطلع نسخة من ٠٤ بايت-ببايت في ران #442.
    private func page(_ app: XCUIApplication) -> XCUIElement {
        let list = app.collectionViews.firstMatch
        return list.exists ? list : app.scrollViews.firstMatch
    }

    /// Scrolls the page until the element is on screen, and waits for the element itself after every
    /// drag instead of sleeping through it.
    ///
    /// **السحب من `ScrollBand`، مش نسبة ٤٥٪ → ١٥٪ من الشاشة.** الـ٤٥٪ كانت بتقع على التايل الثابت
    /// (`safeAreaInset`) في شاشة تقفيل اليوم والقايمة مابيتحركش (ران #510: الميزان مابانش بعد ١٠
    /// سحبات، `SHOT-MISS` الوحيد في اللوج). النافذة الحقيقية بقت في `XCUIApplication.bandWindow`.
    @discardableResult
    private func scroll(_ app: XCUIApplication, to element: XCUIElement, tries: Int = 12) -> Bool {
        app.bandScroll(to: element, list: page(app), footer: app.dayFooter, tries: tries)
    }

    /// سحب بيكمّل لحد ما العنصر يبقى **ظاهر بالكامل** جوّه النافذة، مش `isHittable` وبس:
    /// عنصر مستخبي تحت البانل الثابت بيقول نفسه قابل للدوس، فالسكرول العادي بيقف عنده والحكم
    /// يعدّي على صف مش ظاهر (seq249). الشرط هنا: `isHittable` **و** الإطار جوّه النافذة مع بعض.
    @discardableResult
    private func scrollFully(_ app: XCUIApplication, to element: XCUIElement, tries: Int = 10) -> Bool {
        let list = page(app)
        return app.bandScroll(to: element, list: list, footer: app.dayFooter, tries: 12)
            && app.bandScrollFully(to: element, list: list, footer: app.dayFooter, tries: tries)
    }

    /// The sign-in screen, with no demo data and no account.
    func test01_SignIn() throws {
        let app = app(demo: false)
        app.launch()
        XCTAssertTrue(waitFor(app.textFields["signin.email"]), "sign-in did not render")
        shot(app, "01-sign-in")
    }

    /// Every manager screen, in the order they sit on the tab bar.
    func test02_ManagerScreens() throws {
        let app = app(demo: true)
        app.launch()

        XCTAssertTrue(waitFor(app.staticTexts["home.cash"]), "الرئيسية did not render")
        shot(app, "02-home")

        XCTAssertTrue(app.tabButton("المشتريات", timeout: 30) != nil, "tab bar missing")

        // اليومية is no longer a tab by decision: الرئيسية pushes it.
        let dayClose = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        if reveal(dayClose, in: app) {
            dayClose.tap()
        } else {
            miss("home.dayclose shortcut never became tappable")
        }
        // day.net still exists (QuietHead's trailingID on the "حركة اليوم" band), but that band sits
        // below the fold, and a row that is not on screen is not in the accessibility tree, so a
        // staticTexts lookup for it never matched. The screen's own root is the honest proof that
        // the push landed.
        let dayRoot = app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
        if dayRoot.waitForExistence(timeout: 60) { shot(app, "03-today") }
        else { miss("day.root did not render behind home.dayclose") }

        // **المرساة القايمة والتايل، مش النافذة.** النافذة بتقول آخر الشاشة، والتايل الثابت واقف
        // فوقها — فقياس على `window` بيعدّي عنصر نازل تحت التايل. النافذة الظاهرة هي
        // [أول القايمة، حد التايل]، وأي محتوى لازم ينتهي فوق الحد ده.
        // **المرساة هي `day.footer` (بانل التقفيل) — قرار seq249.** المشكلة مكانتش في المرساة،
        // كانت في السكرول: `bandScroll` بيقف عند أول `isHittable`، والصف المستخبي تحت البانل
        // بيقول نفسه قابل للدوس، فالسكرول بيقف والحكم يعدّي على صف مش ظاهر.
        let dayFooter = app.descendants(matching: .any)["day.footer"].firstMatch
        let dayPage = page(app)
        // **الحافة بتتقري من الشاشة، والحكم عليها يفضل عليها هي.** في #567 القراءة رجعت
        // `(0.0, 395.67)` والتايل الحقيقي كان عند ~٧٤٢، فالشرط قال «الصف نازل تحت الفوتر» على
        // صف ظاهر وسليم في اللقطة (12,463 جنيه، إجمالي المصادر) — أحمر كاذب.
        //
        // الفرق بين «فوتر عالي بجد» و«قراءة لسه بتتحرك» هو **الثبات**: بنقرا نفس العنصر
        // (`day.footer`) كل ربع ثانية، ولما تلات قراءات ورا بعض تتفق (فرق أقل من نص نقطة)
        // بناخد الرقم ده كحافة الفوتر الحقيقية — حتى لو عالية. ساعتها الشرط اللي بعدها بيفشل
        // بالرسالة الحقيقية «الصف نازل تحت حافة الفوتر». مفيش رقم محسوب ولا حد أدنى مفترض،
        // ومفيش تحويل الفشل الحقيقي لفشل قياس: القراءة المتحركة بتستنى، والثابتة بتحكم.
        // **العنصر الغايب بيتقال إنه غايب.** مفيش `window.maxY` ولا أي حافة بديلة: الحافة
        // الوحيدة اللي بنقيس عليها هي `day.footer` الحقيقي، وقاع الشاشة مش فوتر. لو الفوتر
        // أو الصفحة مش في الشجرة، القياس نفسه فشل وبيتقال بالاسم، ومفيش حكم على الصف برقم بديل.
        func dayBand() -> (top: CGFloat, bottom: CGFloat, settled: Bool)? {
            var missing: [String] = []
            if !dayFooter.exists { missing.append("day.footer") }
            if !dayPage.exists { missing.append("page (collectionViews/scrollViews)") }
            if !missing.isEmpty {
                miss("حافة اليومية ماتقاسش — العنصر الغايب: \(missing.joined(separator: " · "))")
                return nil
            }
            func footerEdge() -> CGFloat { dayFooter.frame.minY }
            var edge = footerEdge()
            var readings: [CGFloat] = [edge]
            var agreeing = 0
            for _ in 0 ..< 24 {                                  // سقف ~٦ ثواني
                Thread.sleep(forTimeInterval: 0.25)
                let now = footerEdge()
                readings.append(now)
                agreeing = abs(now - edge) < 0.5 ? agreeing + 1 : 0
                edge = now
                if agreeing >= 3 { break }
            }
            // السقف مش نجاح: قراءة لسه بتتحرك مش حافة فوتر. بنقولها بالقراءات اللي اتاخدت،
            // واللي بيحكم على الصف (الشرط اللي تحت) بيسكت لما القياس نفسه فاشل — الحالتين
            // مايتخلطوش، وكل واحدة بتفشل بصوتها.
            if agreeing < 3 {
                let seen = readings.suffix(8).map { String(format: "%.1f", $0) }.joined(separator: " · ")
                miss("الفوتر مااستقرّش بعد ٦ ثواني — القياس نفسه فشل، مش الصف: آخر القراءات \(seen)")
            }
            return (dayPage.frame.minY, edge, agreeing >= 3)
        }

        // ٠٥ الميزان قبل ٠٤: الميزان قسم فوق كارت التقفيل، والعدّ بيسحب الشاشة لتحت. كل صورة
        // بتتصوّر من مكانها هي، مش من مكان اللي قبلها — وده اللي خلّى ٠٤ و٠٥ يتصوّروا من نفس
        // المكان في ران #442. الصورة بتستنى عنوان «الميزان» نفسه، مش وقت ثابت.
        // **المقياس آخر صف في تفاصيل الميزان، مش حاوية القسم** (حكم المفتش #bkafdw): `day.balance`
        // قسم كامل (العنوان + الكارت) وإطاره بيعدّي حافة التايل شرعيًا — نصّه ظاهر ونصّه تحت
        // الطيّة — فقياسه بيدي أحمر كاذب، والعلاج مش تخفيف الشرط. الصف اللي بيتقص فعلًا في
        // لقطة ١٨ هو `day.balanceLast`، وهو اللي بيتقاس هنا.
        let balanceLast = app.descendants(matching: .any)["day.balanceLast"].firstMatch
        print("SHOT-WAIT: 05-balance on day.balanceLast (آخر صف في تفاصيل الميزان)")
        let reachedBalance = scrollFully(app, to: balanceLast)
        if reachedBalance {
            if let b = dayBand() {
                print("SHOT-CHECK: day.balanceLast frame=\(balanceLast.frame) band=(\(b.top),\(b.bottom)) settled=\(b.settled)")
                if b.settled, balanceLast.frame.maxY > b.bottom + 0.5 {
                    miss("آخر صف ميزان نازل تحت حافة الفوتر: \(balanceLast.frame) footerTop=\(b.bottom)")
                }
            }
            shot(app, "05-balance")
        } else {
            // a picture of where the page actually stopped is evidence; nothing at all is not
            shot(app, "05-balance-not-reached")
            miss("آخر صف ميزان مابانش بالسحب — الصورة 05-balance-not-reached بتوري وين وقفنا")
        }

        // **كارت تنبيه الفطار جزء من الدليل، مش اختياري.** كان بيتخطّى بصمت: ولا صورة ولا شرط،
        // فكارت مغطّى بالفوتر ماكانش يبان في أي رقم. غيابه دلوقتي `miss` — والـmiss بيفشّل
        // التست في الآخر، مش سطر في اللوج.
        let mealCard = app.descendants(matching: .any)["day.mealCard"].firstMatch
        if scrollFully(app, to: mealCard) {
            if let b = dayBand() {
                print("SHOT-CHECK: day.mealCard frame=(\(mealCard.frame)) band=(\(b.top),\(b.bottom)) settled=\(b.settled)")
                if b.settled, mealCard.frame.maxY > b.bottom + 0.5 {
                    miss("كارت تنبيه الفطار بيتقص تحت حافة الفوتر: \(mealCard.frame) footerTop=\(b.bottom)")
                }
            }
        } else {
            miss("كارت تنبيه الفطار مش في الشجرة — «سجّل فطار» مااتقاسش")
        }

        let countField = app.textFields["day.count"]
        if scroll(app, to: countField) {
            // مكان الكارت قبل التركيز، مش بعده: بلوك العجز بيتفتح تحت الخانة في نفس لحظة
            // الكتابة، والقايمة بتتقفل عند حافة الكيبورد. لو الخانة قعدت على الحافة (٣٩٣ —
            // ران #449: الخانة ٤٨٠–٤٩٩ واللوحة من ٥٠٠) السطر بيتقصّ ومابيدخلش شجرة الوصول
            // أصلاً، فالسحب اللي بعد الكتابة مابيلاقيهوش. هنا الكيبورد مقفول، فالسحب آمن.
            // الموضع من نافذة الليست (أول القايمة → حد التايل) مش من ارتفاع الشاشة: التايل
            // الثابت بياخد من أسفل الشاشة، فـ«٤٠٪ من الشاشة» بتقعد تحت حافته.
            if let b0 = dayBand() {
                let limit = b0.top + (b0.bottom - b0.top) * 0.40
                for _ in 0..<4 where b0.settled && countField.frame.minY > limit {
                    // السحب من `ScrollBand` جوّه النافذة، مش من ٧٥٪ من إطار القايمة (التايل هناك).
                    app.bandDrag(page(app), app.dayFooter, towardTop: true,
                                 window: app.windows.firstMatch.frame)
                    Thread.sleep(forTimeInterval: 0.4)
                }
            }
            countField.tap()
            // الخانة بتاخد التركيز بعد الدوسة بلحظة: الكتابة قبلها بتروح هدر
            _ = until(10) { app.keyboards.count > 0 }
            countField.typeText("6900")
            // العدّ أقل من الدرج بـ٢١٤: بلوك التوزيع بيظهر، ومعاه سطر «عجز ٢١٤ جنيه». الصورة
            // بتستنى البلوك نفسه (`day.splitEven`)، والكيبورد بيفضل مفتوح عشان الصورة توري
            // إن السطر مبقاش ورا الشريط.
            let split = app.buttons["day.splitEven"]
            print("SHOT-WAIT: 04-closing-with-shortfall on day.splitEven "
                  + "(بلوك التوزيع بيظهر بس لما العدّ يبقى أقل من الدرج)")
            if split.waitForExistence(timeout: 30) {
                // السطر لازم يبان كامل. غيابه من الشجرة معناه إنه بيتقصّ تحت حافة الكيبورد
                // (العنصر اللي بره الشاشة مش في شجرة الوصول)، فبنسحب لحد ما يدخل — والسحب ده
                // بيقفل الكيبورد، وده مقبول كدليل: السطر كامل ومقروء.
                let deficitLine = app.staticTexts["day.deficit"]
                for _ in 0..<3 where !deficitLine.exists {
                    app.bandDrag(page(app), app.dayFooter, towardTop: true,
                                 window: app.windows.firstMatch.frame)
                    Thread.sleep(forTimeInterval: 0.5)
                }
                let doneBubble = app.buttons["day.countDone"]
                if doneBubble.exists && deficitLine.exists {
                    let barTop = app.keyboards.firstMatch.exists
                        ? min(doneBubble.frame.minY, app.keyboards.firstMatch.frame.minY)
                        : doneBubble.frame.minY
                    for _ in 0..<3 where deficitLine.exists && deficitLine.frame.maxY > barTop - 6 {
                        app.bandDrag(page(app), app.dayFooter, towardTop: true,
                                     window: app.windows.firstMatch.frame)
                        Thread.sleep(forTimeInterval: 0.5)
                    }
                }
                shot(app, "04-closing-with-shortfall")
            } else {
                shot(app, "04-closing-without-shortfall")
                miss("بلوك توزيع العجز ماظهرش بعد عدّ 6900 — الفرق المفروض يظهر قبل التقفيل")
            }
            // الكيبورد بينزل بزراره قبل أي دوسة على حاجة تحته
            if app.buttons["day.countDone"].exists && app.buttons["day.countDone"].isHittable {
                app.buttons["day.countDone"].tap()
            }
            _ = until(10) { app.keyboards.count == 0 }
        } else {
            miss("day.count never became tappable")
            shot(app, "04-closing-with-shortfall-missing")
        }

        // back to الرئيسية, then the tabs in their new order
        if app.navigationBars.buttons.element(boundBy: 0).exists {
            app.navigationBars.buttons.element(boundBy: 0).tap()
            sleep(2)
        } else {
            miss("no back button out of تقفيل اليوم")
        }

        // المشتريات: the list, one receipt photo, and the price history sheet.
        app.tapTab("المشتريات")
        if waitFor(app.staticTexts["buy.total"]) {
            shot(app, "06-purchases")
            // الصورة ليها معرّفها (`buy.photoThumb`). أول `images` في الشجرة كانت أيقونة تاب،
            // فالدوسة عليها رجّعت الرئيسية — وده اللي خلّى ٠٧ نسخة من ٠٢ في ران #442.
            let thumb = app.buttons["buy.photoThumb"].firstMatch
            print("SHOT-WAIT: 07-receipt-photo on buy.savePhotos (زرار المعرض، مش موجود غير جوّاه)")
            if scroll(app, to: thumb) {
                thumb.tap()
                // معرض الفاتورة شاشة كاملة، وزرار «حفظ في الصور» مش موجود غير جوّاه: ظهوره هو
                // الدليل إن الشاشة اللي اتفتحت هي المعرض.
                if app.buttons["buy.savePhotos"].waitForExistence(timeout: 30) {
                    shot(app, "07-receipt-photo")
                    if app.buttons["تم"].exists { app.buttons["تم"].tap() }
                    _ = until(10) { !app.buttons["buy.savePhotos"].exists }
                } else {
                    miss("معرض الفاتورة مافتحش بعد دوسة على buy.photoThumb")
                }
            } else {
                miss("buy.photoThumb مابانش في المشتريات")
            }
            // buy.prices is a ToolbarItem Button carrying that identifier; it is still there, but
            // the navigationBars.buttons query missed it after the receipt sheet was dismissed, so
            // ask for the button anywhere in the app instead of only inside the bar.
            let prices = app.buttons["buy.prices"]
            if prices.waitForExistence(timeout: 20) {
                prices.tap()
                sleep(2)
                shot(app, "08-price-history")
                if app.buttons["تم"].exists { app.buttons["تم"].tap() }
                sleep(1)
            } else {
                miss("buy.prices not found in the navigation bar")
            }
        }

        // الوجبات
        app.tapTab("الوجبات")
        if waitFor(app.staticTexts["meal.cost"]) { shot(app, "09-meals") }
        else { miss("meal.cost did not render on the meals tab") }

        // المخزون is its own tab now
        app.tapTab("المخزون")
        if waitFor(app.staticTexts["inventory.total"], 30) { shot(app, "09b-inventory") }
        else { miss("inventory.total did not render on the stock tab") }

        // المزيد: صفوفه أزرار بمعرّفاتها (`more.account`…)، مش نصوص ساتة — و`staticTexts["المراقبة"]`
        // عمره ما اتطابق حتى وهي على الشاشة (ران #442 و#448: «SHOT-MISS: المزيد never rendered»).
        // وكمان القايمة طويلة: الصف اللي تحت الشاشة مش في شجرة الوصول خالص، فكل صف بيتسحب له
        // الأول وبعدها بيتداس.
        app.tapTab("المزيد")
        let moreRoot = app.descendants(matching: .any).matching(identifier: "more.root").firstMatch
        guard moreRoot.waitForExistence(timeout: 30) else {
            miss("المزيد never rendered")
            return
        }
        shot(app, "10-more")

        // الصفوف بترتيبها على الشاشة، وكل واحد بيتسحب له قبل الدوسة
        let moreRows: [(id: String, shotName: String, title: String)] = [
            ("more.account", "10c-account", "حسابي"),
            ("more.officers", "10d-officers", "الضباط"),
            ("more.issues", "10e-issues", "الصرف"),
        ]
        // دوسة على تاب «المزيد» وهو مفتوح بترجّع القايمة لأولها (`onRetap` في `RootView` بيغيّر
        // الـ`.id`)، فكل صف بيتدوّر عليه من مكان معروف. من غيرها القايمة بتفضل واقفة من الصف
        // اللي قبله، والسحب بيسيب الصف اللي بعده برّه الشريطين (ران #452: الضباط والصرف).
        func backToMoreTop() {
            if app.navigationBars.buttons.element(boundBy: 0).exists {
                app.navigationBars.buttons.element(boundBy: 0).tap()
            }
            sleep(1)
            _ = app.tapTab("المزيد")
            sleep(1)
        }

        for row in moreRows {
            // بالقاعدة المشتركة (`MoreNavigation`): إطار الصف برّه الشريطين + `hittable` قبل
            // الدوسة. `hittable` لوحدها بتكدب — الصف تحت الشريط العايم بيقول `true` والدوسة
            // بتروح للشريط، وده اللي خلّى «حسابي» مافتحش في #451.
            backToMoreTop()
            guard let target = app.moreRowTarget(id: row.id) else {
                miss("صف «\(row.title)» (\(row.id)) مالقاش مكان برّه الشريطين في المزيد")
                continue
            }
            app.tapMoreRow(target)
            if waitFor(app.navigationBars[row.title], 30) { shot(app, row.shotName) }
            else { miss("\(row.title) did not open") }
            backToMoreTop()
        }

        // المراقبة: آخر صف بنفتحه، وبنسيب سحبة الرجوع الأصلية تتجرّب عليه
        backToMoreTop()
        guard let monitorRow = app.moreRowTarget(id: "more.monitor") else {
            miss("صف «المراقبة» (more.monitor) مالقاش مكان برّه الشريطين في المزيد")
            XCTAssertTrue(missed.isEmpty,
                          "pictures this run could not take: " + missed.joined(separator: " | "))
            return
        }
        app.tapMoreRow(monitorRow)
        let pushed = waitFor(app.navigationBars["المراقبة"], 30)
        XCTAssertTrue(pushed, "المراقبة did not open")
        if pushed { shot(app, "11-monitoring") }

        // the native back gesture: a fast drag in from the very left edge
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.5))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 1.0, dy: 0.5))
        start.press(forDuration: 0.02, thenDragTo: end,
                    withVelocity: .fast, thenHoldForDuration: 0.05)
        sleep(2)

        // proof that the screen actually changed: we are back on المزيد
        let backOnMore = app.navigationBars["المزيد"].waitForExistence(timeout: 15)
        if backOnMore {
            print("EDGE-SWIPE: returned to المزيد")
            shot(app, "12-back-on-more")
        } else {
            print("EDGE-SWIPE: still on المراقبة, using the back button")
            if app.navigationBars.buttons.element(boundBy: 0).exists {
                app.navigationBars.buttons.element(boundBy: 0).tap()
                sleep(2)
            }
            shot(app, "12-back-on-more")
        }

        // السجل, pushed from المزيد
        backToMoreTop()
        if let logRow = app.moreRowTarget(id: "more.log") {
            app.tapMoreRow(logRow)
            if waitFor(app.navigationBars["السجل"], 30) { shot(app, "13-log") }
        } else {
            miss("السجل row not found on المزيد")
        }

        XCTAssertTrue(missed.isEmpty,
                      "pictures this run could not take: " + missed.joined(separator: " | "))
    }

    /// The officer's own page, which is a different root for an officer account.
    func test03_OfficerPage() throws {
        let app = app(demo: true, role: "officer")
        app.launch()
        XCTAssertTrue(waitFor(app.staticTexts["officer.balance"]), "officer page did not render")
        shot(app, "14-officer-account")

        if app.buttons["كشفي"].exists {
            app.buttons["كشفي"].tap()
            sleep(1)
            shot(app, "15-officer-statement")
        }
        if app.buttons["سداد"].exists {
            app.buttons["سداد"].tap()
            sleep(1)
            shot(app, "16-officer-payments")
        }

        XCTAssertTrue(missed.isEmpty,
                      "pictures this run could not take: " + missed.joined(separator: " | "))
    }
}

