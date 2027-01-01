import XCTest

/// باب ٥: مسح بالشاشة — كل بند له سطر `XCTAssertTrue` بنفسه، والـref في السجل هو سطر الـassertion
/// بتاع البند نفسه مش سطر التست. اللي بيتقاس: وجود العنصر على الشاشة اللي سطره فيها.
final class Door5SweepAUITests: XCTestCase {

    private enum Kind { case text, button, nav, contains }

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    private func openMore(_ app: XCUIApplication, _ row: String, id: String) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow(id, title: row) } catch { return false }
        return true
    }

    /// بيدوّر على العنصر، ولو مش ظاهر بيسحب على القائمة لحد ١٢ سحبة. مابيفشلش بنفسه —
    /// الـassertion في سطر البند هو اللي بيحكم.
    private func shown(_ app: XCUIApplication, _ kind: Kind, _ text: String, swipes: Int = 12) -> Bool {
        func target() -> XCUIElement {
            switch kind {
            case .text: return app.staticTexts[text]
            case .button: return app.buttons[text]
            case .nav: return app.navigationBars[text]
            case .contains:
                return app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
            }
        }
        if target().exists { return true }
        for _ in 0..<swipes {
            let list = app.collectionViews.firstMatch
            if list.exists { list.swipeUp() } else { app.swipeUp() }
            if target().exists { return true }
        }
        return target().waitForExistence(timeout: 3)
    }


    /// MembersView.swift — ٣ بنود ظاهرة في شاشة «الدعوات والأعضاء».
    func testTheMembersScreenShowsItsSectionInviteAndPicker() {
        let app = demoOwner()
        guard openMore(app, "الدعوات والأعضاء", id: "more.members") else { return XCTFail("«الدعوات والأعضاء» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40),
                      "شاشة «الدعوات والأعضاء» مفتحتش")
        XCTAssertTrue(shown(app, .text, "المسؤولون"), "«المسؤولون» مش على الشاشة (MembersView.swift:144)")
        XCTAssertTrue(shown(app, .button, "+ دعوة نائب مسؤول ميس"), "«+ دعوة نائب مسؤول ميس» مش على الشاشة (MembersView.swift:194)")
        XCTAssertTrue(shown(app, .contains, "العضو"), "«العضو» مش على الشاشة (MembersView.swift:209)")
    }

    /// OpenBooksView.swift — عنوان الشاشة والكروت والأزرار.
    func testTheOpenBooksScreenShowsItsCardsAndButtons() {
        let app = demoOwner()
        guard openMore(app, "بداية الحساب", id: "more.openbooks") else { return XCTFail("«بداية الحساب» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40),
                      "شاشة «بداية الحساب» مفتحتش")
        XCTAssertTrue(shown(app, .nav, "بداية الحساب"), "«بداية الحساب» مش على الشاشة (OpenBooksView.swift:278)")
        XCTAssertTrue(shown(app, .text, "الموجود"), "«الموجود» مش على الشاشة (OpenBooksView.swift:133)")
        XCTAssertTrue(shown(app, .button, "إضافة"), "«إضافة» مش على الشاشة (OpenBooksView.swift:168)")
        XCTAssertTrue(shown(app, .text, "مدين لمين"), "«مدين لمين» مش على الشاشة (OpenBooksView.swift:194)")
        XCTAssertTrue(shown(app, .button, "إضافة دين"), "«إضافة دين» مش على الشاشة (OpenBooksView.swift:202)")
        XCTAssertTrue(shown(app, .contains, "الضابط"), "«الضابط» مش على الشاشة (OpenBooksView.swift:217)")
        XCTAssertTrue(shown(app, .button, "افتح الحساب"), "«افتح الحساب» مش على الشاشة (OpenBooksView.swift:237)")
    }

    /// OpeningBalanceView.swift — عنوان الشاشة والأزرار والبيكر.
    func testTheOpeningBalanceScreenShowsItsButtonsAndPickers() {
        let app = demoOwner()
        guard openMore(app, "رصيد البداية", id: "more.opening") else { return XCTFail("«رصيد البداية» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["رصيد البداية"].waitForExistence(timeout: 40),
                      "شاشة «رصيد البداية» مفتحتش")
        XCTAssertTrue(shown(app, .nav, "رصيد البداية"), "«رصيد البداية» مش على الشاشة (OpeningBalanceView.swift:295)")
        XCTAssertTrue(shown(app, .button, "إضافة بضاعة"), "«إضافة بضاعة» مش على الشاشة (OpeningBalanceView.swift:213)")
        XCTAssertTrue(shown(app, .button, "إضافة"), "«إضافة» مش على الشاشة (OpeningBalanceView.swift:227)")
        XCTAssertTrue(shown(app, .contains, "الضابط"), "«الضابط» مش على الشاشة (OpeningBalanceView.swift:280)")
        door5Shot(app, "الشاشة")
        door5Finish("الشاشة")
    }
}
