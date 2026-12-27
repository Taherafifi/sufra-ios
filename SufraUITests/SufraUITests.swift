import XCTest

final class SufraUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
        ShotLedger.shared.reset()
    }

    /// لقطة اللي بيحصل. اللقطة المتكررة (نفس بايتات اللي قبلها) ماب تتعلّقش: مش دليل تاني،
    /// وبتعمل مجموعة تكرار في الأرتيفاكت. `distinctShot` بيسحب سحبة ويعيد قبل ما يستسلم.
    private func attach(_ app: XCUIApplication, _ name: String) {
        guard let shot = app.distinctShot(name) else {
            print("SHOT-SKIP: \(name) — نسخة من صورة قبلها، مش هتتعلّق")
            return
        }
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func freshApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        return app
    }

    /// المشوار كامل من غير أسرار: الدخول بيحصل على الديمو (`SUFRA_DEMO=1`)، ومفيش إيميل ولا كلمة سر
    /// في الريبو. الدخول بالإيميل نفسه متغطي في `testB_LockoutAfterFiveWrongPasswords` وفي تستات
    /// الدخول التانية، فاللي بيتقاس هنا: من الجلسة المفتوحة → الرئيسية → تقفيل اليوم → حسابي →
    /// خروج → شاشة الدخول تاني.
    func testA_SignInAndScreens() throws {
        let app = freshApp()
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()

        let cash = app.staticTexts["home.cash"]
        let signedIn = cash.waitForExistence(timeout: 120)
        attach(app, "02-after-signin")
        if !signedIn {
            print("SHOTS: sign-in did not reach الرئيسية")
            print(app.debugDescription)
        }
        XCTAssertTrue(signedIn, "sign-in did not reach الرئيسية")
        print("SHOTS: signed in and الرئيسية rendered")

        // اليومية is no longer a tab by decision: the day close is pushed from الرئيسية
        let dayClose = app.descendants(matching: .any).matching(identifier: "home.dayclose").firstMatch
        if dayClose.waitForExistence(timeout: 20) {
            dayClose.tap()
            // الشاشة نفسها (`day.root`) هي الدليل إنها فتحت؛ وكل قسم بعدها بيتصوّر بعنصره هو
            // (`day.balanced`/`day.gap`، وخانة العدّ، و«أيام مقفولة») — List ما بتبنيش صفوف برّه الشاشة.
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                            .waitForExistence(timeout: 40),
                          "تقفيل اليوم did not open at all")
            // ٠٣-day من فوق، وبعدها قسم قسم بعنصره. قبل كده كانت `03-day-scroll1/2/3` بعد تلات
            // سحبات عمياء — وطلعوا تلات صور متطابقة بايت-ببايت في #441 و#442، لأن الصفحة كانت
            // خلصت والسحب مابيحركش حاجة.
            attach(app, "03-day")
            // (الاسم، العنصر، لازم يبقى قابل للدوس؟) — العنوان مش زرار، فكفاية إنه بقى في الشجرة
            let sections: [(String, XCUIElement, Bool)] = [
                // **آخر صف في تفاصيل الميزان، مش حاوية القسم** (#bkafdw): `day.balance` إطاره
                // بيعدّي حافة التايل شرعيًا، و`day.balanced`/`day.gap` رأس الكارت مش الميزان.
                ("03-day-balance", app.descendants(matching: .any)
                    .matching(identifier: "day.balanceLast").firstMatch, true),
                ("03-day-closing", app.textFields["day.count"], true),
                // الصف الأول في «أيام مقفولة»، مش عنوان القسم: العنوان بيبان مع خانة العدّ في
                // نفس الشاشة، فالصورة بتطلع نسخة من ٠٣-day-closing واترمت في ران #453.
                ("03-day-closed", app.descendants(matching: .any)
                    .matching(identifier: "day.closedRow").firstMatch, false)
            ]
            for (name, element, needHittable) in sections {
                if app.scrollShotPage(to: element, needHittable: needHittable) {
                    attach(app, name)
                } else {
                    print("SHOTS: \(name) — العنصر مابانش بالسحب، فالصورة مش موجودة")
                }
            }
            // **كارت تنبيه الفطار: غيابه فشل، مش سطر في اللوج.** قبل كده ماكانش بيتقاس خالص،
            // فكارت مغطّى بالفوتر كان بيعدّي من غير ما حد يشوفه.
            let mealCard = app.descendants(matching: .any).matching(identifier: "day.mealCard").firstMatch
            XCTAssertTrue(app.scrollShotPage(to: mealCard),
                          "كارت تنبيه الفطار (day.mealCard) مش في الشجرة — «سجّل فطار» مااتقاسش")
            if mealCard.exists {
                let footer = app.descendants(matching: .any).matching(identifier: "day.footer").firstMatch
                if footer.exists {
                    XCTAssertLessThanOrEqual(mealCard.frame.maxY, footer.frame.minY + 0.5,
                                             "كارت تنبيه الفطار نازل تحت حافة الفوتر: "
                                             + "\(mealCard.frame) footerTop=\(footer.frame.minY)")
                }
                attach(app, "03-day-meal")
            }
            print("SHOTS: day screen walked — الميزان والتقفيل وأيام مقفولة وكارت الفطار")
            if app.navigationBars.buttons.element(boundBy: 0).exists {
                app.navigationBars.buttons.element(boundBy: 0).tap()
            }
            sleep(2)
        } else {
            XCTFail("the تقفيل اليوم shortcut is not on الرئيسية, so 03-day is missing")
        }

        // sign out lives in حسابي, reached from المزيد. The row is `more.account`, not the text
        // «حسابي»: it sits deep in المزيد's list, and a SwiftUI List keeps off-screen rows out of the
        // accessibility tree — `staticTexts["حسابي"]` waited 20s and found nothing in run #431, so
        // nothing after it ever ran. `openMoreRow` scrolls to the row and names the frame it used.
        XCTAssertTrue(app.tapTab("المزيد", timeout: 20), "تاب المزيد مافتحش، فحسابي مش هيتوصل")
        do {
            try app.openMoreRow("more.account", title: "حسابي")
        } catch {
            XCTFail("صف «حسابي» (more.account) مافتحش من المزيد")
            return
        }
        let signOut = app.buttons["account.signOut"]
        XCTAssertTrue(signOut.waitForExistence(timeout: 20),
                      "زرار «خروج من الحساب» مش على شاشة حسابي")
        // A `.plain` button inside a List row can exist and still take no tap (the trash buttons in
        // #430). Asserting hittable is what separates «الزرار ميّت» from «الزرار مالوش أثر».
        XCTAssertTrue(signOut.isHittable,
                      "زرار «خروج من الحساب» موجود بس مش بيتداس — إطاره \(signOut.frame)")
        signOut.tap()
        let confirm = app.buttons["خروج"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10),
                      "«خروج من الحساب» ماسألش الأول — الديالوج ماظهرش")
        confirm.tap()
        sleep(2)
        XCTAssertTrue(app.textFields["signin.email"].waitForExistence(timeout: 30),
                      "الخروج رجع من غير شاشة الدخول: signin.email مش موجود")
    }

    func testB_LockoutAfterFiveWrongPasswords() throws {
        let app = freshApp()
        app.launch()

        let emailField = app.textFields["signin.email"]
        XCTAssertTrue(emailField.waitForExistence(timeout: 90))
        emailField.tap()
        emailField.typeText("lockout-probe@example.invalid")

        let passwordField = app.secureTextFields["signin.password"]
        passwordField.tap()
        passwordField.typeText("definitely-wrong")

        for attempt in 1...5 {
            app.buttons["signin.submit"].tap()
            sleep(3)
            print("LOCKOUT: attempt \(attempt) done")
        }

        let locked = app.staticTexts["signin.lockout"]
        let appeared = locked.waitForExistence(timeout: 30)
        attach(app, "04-lockout")
        if appeared {
            print("LOCKOUT: message = " + locked.label)
        } else {
            print("LOCKOUT: no lockout message")
            print(app.debugDescription)
        }
        XCTAssertTrue(appeared, "the five-attempt lockout did not engage")
    }
}
