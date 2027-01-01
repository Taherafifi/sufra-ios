import XCTest

/// باب ٥: شيت إضافة وجبة — القسم والعنوان وأزرار الشيت اللي كانت «غير مغطى» في سجل الـ١١٨٥.
/// التست بيفتح الشيت ويقفله بـ«إلغاء» — مفيش وجبة بتتسجل.
final class Door5MealSheetUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// MealsView.swift:809 قسم «الوجبة» · :812 عنوان «النوع» · :972 «إلغاء» · :975 «سجّل».
    func testTheAddMealSheetShowsItsSectionAndButtons() {
        let app = demoOwner()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120), "الرئيسية did not render")
        XCTAssertTrue(app.tapTab("الوجبات"), "تاب الوجبات مش في التاب بار")
        let add = app.buttons["meal.add"]
        XCTAssertTrue(add.waitForExistence(timeout: 30), "زرار + مش في شاشة الوجبات")
        add.tap()

        let door5_902 = app.staticTexts["الوجبة"].waitForExistence(timeout: 20)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 809, text: "الوجبة", ok: door5_902)
        XCTAssertTrue(door5_902,
        "قسم «الوجبة» مش في شيت إضافة الوجبة (MealsView.swift:809)")
        let kind = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "النوع")).firstMatch
        let door5_1080 = kind.waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 812, text: "النوع", ok: door5_1080)
        XCTAssertTrue(door5_1080,
        "عنوان «النوع» مش في شيت إضافة الوجبة (MealsView.swift:812)")
        let door5_246 = app.buttons["إلغاء"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 972, text: "إلغاء", ok: door5_246)
        XCTAssertTrue(door5_246,
        "«إلغاء» مش في شيت إضافة الوجبة (MealsView.swift:972)")
        let door5_762 = app.buttons["سجّل"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "MealsView.swift", line: 975, text: "سجّل", ok: door5_762)
        XCTAssertTrue(door5_762,
        "«سجّل» مش في شيت إضافة الوجبة (MealsView.swift:975)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
