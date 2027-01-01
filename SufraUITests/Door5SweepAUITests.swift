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
        let door5_910 = shown(app, .text, "المسؤولون")
        Door5ItemPrinter.line(file: "MembersView.swift", line: 144, text: "المسؤولون", ok: door5_910)
        XCTAssertTrue(door5_910,
        "«المسؤولون» مش على الشاشة (MembersView.swift:144)")
        let door5_365 = shown(app, .button, "+ دعوة نائب مسؤول ميس")
        Door5ItemPrinter.line(file: "MembersView.swift", line: 194, text: "+ دعوة نائب مسؤول ميس", ok: door5_365)
        XCTAssertTrue(door5_365,
        "«+ دعوة نائب مسؤول ميس» مش على الشاشة (MembersView.swift:194)")
        let door5_1091 = shown(app, .contains, "العضو")
        Door5ItemPrinter.line(file: "MembersView.swift", line: 209, text: "العضو", ok: door5_1091)
        XCTAssertTrue(door5_1091,
        "«العضو» مش على الشاشة (MembersView.swift:209)")
    }

    /// OpenBooksView.swift — عنوان الشاشة والكروت والأزرار.
    func testTheOpenBooksScreenShowsItsCardsAndButtons() {
        let app = demoOwner()
        guard openMore(app, "بداية الحساب", id: "more.openbooks") else { return XCTFail("«بداية الحساب» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40),
                      "شاشة «بداية الحساب» مفتحتش")
        let door5_633 = shown(app, .nav, "بداية الحساب")
        Door5ItemPrinter.line(file: "OpenBooksView.swift", line: 278, text: "بداية الحساب", ok: door5_633)
        XCTAssertTrue(door5_633,
        "«بداية الحساب» مش على الشاشة (OpenBooksView.swift:278)")
        let door5_942 = shown(app, .text, "الموجود")
        Door5ItemPrinter.line(file: "OpenBooksView.swift", line: 133, text: "الموجود", ok: door5_942)
        XCTAssertTrue(door5_942,
        "«الموجود» مش على الشاشة (OpenBooksView.swift:133)")
        let door5_776 = shown(app, .button, "إضافة")
        Door5ItemPrinter.line(file: "OpenBooksView.swift", line: 168, text: "إضافة", ok: door5_776)
        XCTAssertTrue(door5_776,
        "«إضافة» مش على الشاشة (OpenBooksView.swift:168)")
        let door5_945 = shown(app, .text, "مدين لمين")
        Door5ItemPrinter.line(file: "OpenBooksView.swift", line: 194, text: "مدين لمين", ok: door5_945)
        XCTAssertTrue(door5_945,
        "«مدين لمين» مش على الشاشة (OpenBooksView.swift:194)")
        let door5_778 = shown(app, .button, "إضافة دين")
        Door5ItemPrinter.line(file: "OpenBooksView.swift", line: 202, text: "إضافة دين", ok: door5_778)
        XCTAssertTrue(door5_778,
        "«إضافة دين» مش على الشاشة (OpenBooksView.swift:202)")
        let door5_1126 = shown(app, .contains, "الضابط")
        Door5ItemPrinter.line(file: "OpenBooksView.swift", line: 217, text: "الضابط", ok: door5_1126)
        XCTAssertTrue(door5_1126,
        "«الضابط» مش على الشاشة (OpenBooksView.swift:217)")
        let door5_947 = shown(app, .button, "افتح الحساب")
        Door5ItemPrinter.line(file: "OpenBooksView.swift", line: 237, text: "افتح الحساب", ok: door5_947)
        XCTAssertTrue(door5_947,
        "«افتح الحساب» مش على الشاشة (OpenBooksView.swift:237)")
    }

    /// OpeningBalanceView.swift — عنوان الشاشة والأزرار والبيكر.
    func testTheOpeningBalanceScreenShowsItsButtonsAndPickers() {
        let app = demoOwner()
        guard openMore(app, "رصيد البداية", id: "more.opening") else { return XCTFail("«رصيد البداية» مش في المزيد") }
        XCTAssertTrue(app.navigationBars["رصيد البداية"].waitForExistence(timeout: 40),
                      "شاشة «رصيد البداية» مفتحتش")
        let door5_616 = shown(app, .nav, "رصيد البداية")
        Door5ItemPrinter.line(file: "OpeningBalanceView.swift", line: 295, text: "رصيد البداية", ok: door5_616)
        XCTAssertTrue(door5_616,
        "«رصيد البداية» مش على الشاشة (OpeningBalanceView.swift:295)")
        let door5_781 = shown(app, .button, "إضافة بضاعة")
        Door5ItemPrinter.line(file: "OpeningBalanceView.swift", line: 213, text: "إضافة بضاعة", ok: door5_781)
        XCTAssertTrue(door5_781,
        "«إضافة بضاعة» مش على الشاشة (OpeningBalanceView.swift:213)")
        let door5_782 = shown(app, .button, "إضافة")
        Door5ItemPrinter.line(file: "OpeningBalanceView.swift", line: 227, text: "إضافة", ok: door5_782)
        XCTAssertTrue(door5_782,
        "«إضافة» مش على الشاشة (OpeningBalanceView.swift:227)")
        let door5_1131 = shown(app, .contains, "الضابط")
        Door5ItemPrinter.line(file: "OpeningBalanceView.swift", line: 280, text: "الضابط", ok: door5_1131)
        XCTAssertTrue(door5_1131,
        "«الضابط» مش على الشاشة (OpeningBalanceView.swift:280)")
        door5Shot(app, "الشاشة")
        door5Finish("الشاشة")
    }
}
