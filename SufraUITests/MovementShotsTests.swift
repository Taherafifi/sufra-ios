import XCTest

/// حركة جديدة as it looks on the phone, photographed for a decision about the form: the type picker,
/// the officer picker, the date, the eaters row, the save button, and the grey sentence under the
/// button that says the entry does not move the drawer.
///
/// The form only works with the books open, so the test opens them first when the demo document
/// arrives with them closed. Demo data only: the write lands in the in-memory demo document.
final class MovementShotsTests: XCTestCase {

    override func setUpWithError() throws { continueAfterFailure = true }

    private func demoApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        return app
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        print("SHOT: " + name)
    }

    func test01_NewMovementForm() throws {
        let app = demoApp()
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 60) else {
            XCTFail("الرئيسية did not render in demo mode")
            return
        }
        guard app.tapTab("المزيد") else {
            XCTFail("the المزيد tab is not in the bar")
            return
        }
        do {
            try app.openMoreRow("more.movement", title: "حركة جديدة")
        } catch {
            XCTFail("حركة جديدة did not open")
            return
        }
        snap(app, "movement-0-opened")

        let closed = app.staticTexts["الكتب لسه مفتحتش."].firstMatch
        if closed.exists {
            app.buttons["بداية الحساب"].firstMatch.tap()
            _ = app.navigationBars["بداية الحساب"].waitForExistence(timeout: 20)
            Thread.sleep(forTimeInterval: 1.5)
            snap(app, "movement-1-open-books")

            let open = app.buttons["افتح الحساب"].firstMatch
            if open.waitForExistence(timeout: 10) { open.tap() }
            Thread.sleep(forTimeInterval: 3)

            if closed.exists {
                // nothing to open with: fill the demo month first, then open again
                let fill = app.buttons["املا شهر تجريبي (بيانات وهمية)"].firstMatch
                if fill.waitForExistence(timeout: 5) {
                    fill.tap()
                    let confirm = app.buttons["املا شهر تجريبي"].firstMatch
                    if confirm.waitForExistence(timeout: 5) { confirm.tap() }
                    Thread.sleep(forTimeInterval: 3)
                }
                let again = app.buttons["افتح الحساب"].firstMatch
                if again.exists { again.tap() }
                Thread.sleep(forTimeInterval: 3)
            }
            snap(app, "movement-2-after-open")
            if app.navigationBars.buttons.element(boundBy: 0).exists {
                app.navigationBars.buttons.element(boundBy: 0).tap()
                Thread.sleep(forTimeInterval: 2)
            }
        }

        if app.staticTexts["الكتب لسه مفتحتش."].firstMatch.exists {
            snap(app, "movement-3-still-closed")
            XCTFail("the books would not open, so the form cannot be photographed working")
            return
        }

        // ١ — the form as it opens: type picker, officer picker, amount, date
        snap(app, "movement-4-form-top")

        // ٢ — down to the save button and the grey sentence under it
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        snap(app, "movement-5-form-bottom")
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        snap(app, "movement-6-form-foot")

        // ٣ — a meal movement, so the eaters row is on screen too
        let picker = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", "نوع الحركة")).firstMatch
        guard picker.waitForExistence(timeout: 10) else {
            print("SHOT-MISS: the نوع الحركة picker is not on the screen")
            return
        }
        picker.tap()
        Thread.sleep(forTimeInterval: 1.5)
        let meal = app.buttons["وجبة"].firstMatch
        let mealItem = app.menuItems["وجبة"].firstMatch
        if meal.waitForExistence(timeout: 5) {
            meal.tap()
        } else if mealItem.exists {
            mealItem.tap()
        } else {
            snap(app, "movement-7-picker-open")
            print("SHOT-MISS: the type menu did not show «وجبة»")
            return
        }
        Thread.sleep(forTimeInterval: 2)
        snap(app, "movement-7-meal-top")
        app.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        snap(app, "movement-8-meal-bottom")
    }
}
