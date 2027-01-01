import XCTest

/// باب ٥: سطر المكوّن في شيت إضافة الوجبة — سعر الوحدة وعلامة القطع وقسم الحساب.
/// التست بيضيف سطر مكوّن فاضي وبيقفل الشيت بـ«إلغاء» — مفيش وجبة بتتسجل.
final class Door5MealLineUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// الفورم طويل، فبننزل لحد ما العنصر يظهر (بحد أقصى ١٠ سحبات).
    @discardableResult
    private func scrollUntil(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 10) -> Bool {
        var done = 0
        while !element.exists && done < swipes {
            app.swipeUp()
            done += 1
        }
        return element.waitForExistence(timeout: 5)
    }

    /// MealsView.swift:852 «سعر الوحدة» · :859 «بالقطعة» · :914 قسم «الحساب».
    func testTheMealLineShowsItsPriceAndPiecesAndTheTotals() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        XCTAssertTrue(app.tapTab("الوجبات"), "تاب الوجبات مش في التاب بار")
        let add = app.buttons["meal.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 30), "زرار + مش في شاشة الوجبات")
        add.tap()

        XCTAssertTrue(app.staticTexts["الوجبة"].waitForExistence(timeout: 20),
                      "شيت إضافة الوجبة مفتحش (MealsView.swift:809)")

        // المسودة بتفتح من غير سطور مكونات، فبنضيف سطر عشان حقول السطر تترندر.
        let addLine = app.buttons["meal.addLine"]
        XCTAssertTrue(scrollUntil(addLine, in: app), "زرار «ضيف صنف» مش في شيت إضافة الوجبة (MealsView.swift:868)")
        addLine.tap()

        let price = app.textFields["سعر الوحدة"]
        let door5_1083 = scrollUntil(price, in: app)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 852, text: "سعر الوحدة", ok: door5_1083)
        XCTAssertTrue(door5_1083,
        "خانة «سعر الوحدة» مش في سطر المكوّن (MealsView.swift:852)")

        let pieces = app.switches.matching(NSPredicate(format: "label == %@ OR identifier == %@",
                                                       "بالقطعة", "meal.pieces")).firstMatch
        let door5_1084 = scrollUntil(pieces, in: app)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 859, text: "بالقطعة", ok: door5_1084)
        XCTAssertTrue(door5_1084,
        "علامة «بالقطعة» مش في سطر المكوّن (MealsView.swift:859)")

        let calc = app.staticTexts["الحساب"]
        let door5_906 = scrollUntil(calc, in: app, swipes: 12)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 914, text: "الحساب", ok: door5_906)
        XCTAssertTrue(door5_906,
        "قسم «الحساب» مش في شيت إضافة الوجبة (MealsView.swift:914)")

        app.buttons["إلغاء"].firstMatch.tap()
    }
}
