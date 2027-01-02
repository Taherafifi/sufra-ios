import XCTest

/// باب ٥ — الدفعة الأولى، تكملة: شاشات مفيهاش شرط على البنود اللي تحتها.

/// الوجبات — تاب «الوجبات».
/// MealsView.swift:450 «وجبات محفوظة» (رأس كارت الوجبات المحفوظة) · :663 «اختار الصنف» (سطر المكوّن)
/// · :968 عنوان الشيت «وجبة جديدة» / «تعديل وجبة».
final class Door5GapMealsUITests: XCTestCase {

    private func openMeals(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        return app.tapTab("الوجبات")
    }

    @discardableResult
    private func scrollUntil(_ element: XCUIElement, in app: XCUIApplication, swipes: Int = 12) -> Bool {
        var done = 0
        while !element.exists && done < swipes {
            let list = app.collectionViews.firstMatch
            if list.exists { list.swipeUp() } else { app.swipeUp() }
            done += 1
        }
        return element.waitForExistence(timeout: 5)
    }

    /// «وجبات محفوظة» على شاشة الوجبات، وعنوان شيت الإضافة.
    func testTheMealsScreenAndTheNewMealSheetRecordTheirTitles() {
        let app = door5DemoOwner()
        guard openMeals(app) else { return XCTFail("تاب «الوجبات» مش في الشريط") }
        XCTAssertTrue(app.navigationBars["الوجبات"].waitForExistence(timeout: 40), "الوجبات مافتحتش")

        _ = scrollUntil(app.staticTexts["وجبات محفوظة"], in: app)
        door5Record(app, .text, "وجبات محفوظة", file: "MealsView.swift", line: 450)
        // السطر الإرشادي جوّه نفس الكارت، وظاهر طول ما فيه وجبات محفوظة.
        door5Record(app, .contains, "دوس على وجبة محفوظة تفتح وجبة جديدة بنفس المكوّنات.",
                    file: "MealsView.swift", line: 471)

        let add = app.buttons["meal.add"]
        guard add.waitForExistence(timeout: 30) else { return XCTFail("زرار + مش في شاشة الوجبات") }
        add.tap()
        guard app.navigationBars["وجبة جديدة"].waitForExistence(timeout: 30) else {
            return XCTFail("شيت «وجبة جديدة» مافتحش")
        }
        // عنوان الشريط في الشيت بيوصل كـidentifier مش كـlabel (نفس السبب اللي كتبه
        // `Door5SweepSupport.swift:53-55` لوجود `.navid`).
        door5Record(app, .navid, "وجبة جديدة", file: "MealsView.swift", line: 968)

        // سطر المكوّن: «اختار الصنف» نص السطر وهو فاضي (Text جوّه زرار).
        let addLine = app.buttons["meal.addLine"]
        guard scrollUntil(addLine, in: app) else { return XCTFail("زرار «ضيف صنف» مش في الشيت") }
        addLine.tap()
        door5Record(app, .text, "اختار الصنف", file: "MealsView.swift", line: 663)

        app.buttons["إلغاء"].firstMatch.tap()
        door5Finish("الوجبات")
    }

    /// «تعديل وجبة»: نفس الشيت بس في وضع التعديل — بيتفتح من صف وجبة محفوظة.
    func testTheEditMealSheetRecordsItsTitle() {
        let app = door5DemoOwner()
        guard openMeals(app) else { return XCTFail("تاب «الوجبات» مش في الشريط") }
        XCTAssertTrue(app.navigationBars["الوجبات"].waitForExistence(timeout: 40), "الوجبات مافتحتش")

        // صف الوجبة المحفوظة اللي بيفتح «تعديل وجبة» اسمه في الديمو «غدا الضباط»
        // (`DemoData.swift:68`). `cells.element(boundBy: 0)` كان بيدوس على أول خلية في الشجرة
        // ومش مضمون إنها الوجبة نفسها، فالتحقق بالاسم وسحب لحد ما تبان.
        let meal = app.staticTexts.matching(NSPredicate(format: "label == %@", "غدا الضباط")).firstMatch
        guard scrollUntil(meal, in: app) else {
            return XCTFail("مفيش وجبة محفوظة اسمها «غدا الضباط» على شاشة الوجبات")
        }
        meal.tap()
        guard app.navigationBars["تعديل وجبة"].waitForExistence(timeout: 40) else {
            return XCTFail("شيت «تعديل وجبة» مافتحش من صف محفوظ")
        }
        door5Record(app, .navid, "تعديل وجبة", file: "MealsView.swift", line: 968)
        app.buttons["إلغاء"].firstMatch.tap()
        door5Finish("تعديل وجبة")
    }
}

/// الدعوات والأعضاء — `more.members`. كارت دعوة النائب ظاهر لأن الديمو فيه نائب.
/// MembersView.swift:159 «دعوة نائب:».
final class Door5GapMembersUITests: XCTestCase {

    func testTheDeputyInviteCardRecordsItsLine() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.members", title: "الدعوات والأعضاء") } catch {
            return XCTFail("«الدعوات والأعضاء» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["الدعوات والأعضاء"].waitForExistence(timeout: 40),
                      "شاشة الأعضاء مافتحتش")

        // النص على الشاشة «دعوة نائب: » + اسم النائب (`MembersView.swift:159`)، فالمساواة بالحرف
        // على «دعوة نائب:» مابتطابقش — البحث بالاحتواء.
        var swipes = 0
        let deputyLine = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "دعوة نائب:")).firstMatch
        while !deputyLine.exists && swipes < 8 { app.swipeUp(); swipes += 1 }
        door5Record(app, .contains, "دعوة نائب:", file: "MembersView.swift", line: 159)
        door5Finish("الدعوات والأعضاء")
    }
}

/// حسابي — `more.account`، وشاشة تغيير الإيميل اللي بتفتح منها.
/// AccountView.swift:186 «حسابي» (العنوان) · :262 «تغيير الإيميل» (عنوان الشاشة)
/// · :215 «كلمة السر الحالية» (عنوان القسم).
///
/// **:216** «كلمة السر الحالية» (خانة `SecureField` بنفس النص) مش مسجّل هنا: نفس النص على نفس
/// الشاشة مرتين (عنوان القسم وخانة كلمة السر)، والـ`door5Record` مالوش نوع `secureTextFields`،
/// فأي استعلام بيلاقي العنوان مش بيثبت الخانة. محتاج `case secure` في `Door5Kind`.
final class Door5GapAccountUITests: XCTestCase {

    private func openAccount(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.account", title: "حسابي") } catch { return false }
        return app.navigationBars["حسابي"].waitForExistence(timeout: 40)
    }

    func testTheAccountScreenAndTheEmailScreenRecordTheirTitles() {
        let app = door5DemoOwner()
        guard openAccount(app) else { return XCTFail("«حسابي» مافتحتش من المزيد") }
        door5Record(app, .nav, "حسابي", file: "AccountView.swift", line: 186)

        var swipes = 0
        while !app.staticTexts["تغيير الإيميل"].exists && swipes < 10 { app.swipeUp(); swipes += 1 }
        let row = app.staticTexts["تغيير الإيميل"].firstMatch
        guard row.waitForExistence(timeout: 20) else { return XCTFail("صف «تغيير الإيميل» مش في حسابي") }
        row.tap()
        guard app.navigationBars["تغيير الإيميل"].waitForExistence(timeout: 30) else {
            return XCTFail("شاشة «تغيير الإيميل» مافتحتش")
        }
        door5Finish("حسابي وتغيير الإيميل")
    }
}

/// بداية الحساب — `more.openbooks`. الكروت والزرار ظاهرين في حالة الديمو.
/// OpenBooksView.swift:160 «عهدة مع مين» · :177 «عجز على مين» · :185 «إضافة عجز».
final class Door5GapOpenBooksUITests: XCTestCase {

    func testTheOpenBooksCardsRecordTheirTitles() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المزيد") else { return XCTFail("تاب «المزيد» مش في الشريط") }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return XCTFail("المزيد مافتحش") }
        do { try app.openMoreRow("more.openbooks", title: "بداية الحساب") } catch {
            return XCTFail("«بداية الحساب» مافتحتش من المزيد")
        }
        XCTAssertTrue(app.navigationBars["بداية الحساب"].waitForExistence(timeout: 40),
                      "شاشة بداية الحساب مافتحتش")

        var swipes = 0
        while !app.staticTexts["عجز على مين"].exists && swipes < 12 { app.swipeUp(); swipes += 1 }
        door5Record(app, .text, "عهدة مع مين", file: "OpenBooksView.swift", line: 160)
        door5Record(app, .text, "عجز على مين", file: "OpenBooksView.swift", line: 177)
        door5Record(app, .button, "إضافة عجز", file: "OpenBooksView.swift", line: 185)
        door5Finish("بداية الحساب")
    }
}

/// المشتريات — شيت «مشتريات جديدة» وحقوله.
/// PurchasesView.swift:1030 العنوان · :897 «الكمية» · :906 «الإجمالي».
final class Door5GapPurchasesUITests: XCTestCase {

    func testTheNewPurchaseSheetRecordsItsTitleAndFields() {
        let app = door5DemoOwner()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return XCTFail("الرئيسية مافتحتش") }
        guard app.tapTab("المشتريات") else { return XCTFail("تاب «المشتريات» مش في الشريط") }
        let add = app.buttons["buy.add"]
        guard add.waitForExistence(timeout: 30) else { return XCTFail("زرار + مش في شاشة المشتريات") }
        add.tap()
        guard app.navigationBars["مشتريات جديدة"].waitForExistence(timeout: 30) else {
            return XCTFail("شيت «مشتريات جديدة» مافتحش")
        }

        door5Record(app, .nav, "مشتريات جديدة", file: "PurchasesView.swift", line: 1030)
        door5Record(app, .textfield, "الكمية", file: "PurchasesView.swift", line: 897)
        door5Record(app, .textfield, "الإجمالي", file: "PurchasesView.swift", line: 906)
        door5Finish("مشتريات جديدة")
    }
}
