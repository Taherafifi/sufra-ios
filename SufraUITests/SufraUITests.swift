import XCTest

final class SufraUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func attach(_ name: String, _ shot: XCUIScreenshot) {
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
        attach("02-after-signin", app.screenshot())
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
            // الشاشة نفسها (`day.root`) هي الدليل إنها فتحت؛ `day.net` نص في نصّها وList ما بتبنيش
            // صفوف برّه الشاشة، فبنمرّر له بعدها.
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "day.root").firstMatch
                            .waitForExistence(timeout: 40),
                          "تقفيل اليوم did not open at all")
            let net = app.descendants(matching: .any).matching(identifier: "day.net").firstMatch
            for _ in 0..<6 where !net.exists { app.swipeUp(); sleep(1) }
            if net.waitForExistence(timeout: 20) {
                attach("03-day", app.screenshot())
                print("SHOTS: day screen rendered")
                for i in 1...3 {
                    app.swipeUp()
                    sleep(1)
                    attach("03-day-scroll\(i)", app.screenshot())
                }
                print("SHOTS: day screen scrolled to the balance")
            } else {
                XCTFail("تقفيل اليوم did not render, so 03-day is missing from the build's pictures")
            }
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
        attach("04-lockout", app.screenshot())
        if appeared {
            print("LOCKOUT: message = " + locked.label)
        } else {
            print("LOCKOUT: no lockout message")
            print(app.debugDescription)
        }
        XCTAssertTrue(appeared, "the five-attempt lockout did not engage")
    }
}
