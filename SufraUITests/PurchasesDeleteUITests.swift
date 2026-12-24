import XCTest

/// مسار الحذف كامل من غير ما نلمس ديمو التطبيق: التست بيعمل الشراء بنفسه من الفورم (آجل، غير
/// مدفوع، على مورد مفيش عليه أي سداد)، وبعدين يحذفه ويتأكد إنه في السلة ويرجّعه.
final class PurchasesDeleteUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    /// يكتب في حقل. الحقل الغايب فشل مش مرور صامت: في #411 حقل «الدفع من» ما ظهرش
    /// (اختيار «آجل» ما اشتغلش) والتست كمّل وحفظ الصف مدفوع، والفشل بان في مكان تاني خالص.
    private func fill(_ field: XCUIElement, _ text: String, _ name: String) {
        XCTAssertTrue(field.waitForExistence(timeout: 20), "الحقل \(name) ماظهرش في الفورم")
        guard field.exists else { return }
        field.tap()
        field.typeText(text)
    }

    func testAPurchaseGoesToTheTrashAndComesBack() throws {
        let app = launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")

        guard app.tapTab("المشتريات") else {
            XCTFail("تاب المشتريات مش ظاهر"); return
        }
        let add = app.buttons["buy.add"]
        guard add.waitForExistence(timeout: 30) else {
            XCTFail("زر الإضافة مش في المشتريات"); return
        }
        add.tap()

        // ١) شراء آجل غير مدفوع من الفورم
        fill(app.textFields["buy.item"], "شاي", "buy.item")
        fill(app.textFields["buy.qty"], "2", "buy.qty")
        fill(app.textFields["buy.totalField"], "150", "buy.totalField")

        // الدفع: «آجل» — من غير كده الصف مدفوع والحارس بيرفض حذفه.
        // القايمة المنسدلة بتعرض الخيارات بـlabel مش بـidentifier، وفلتر السجل ورا الشيت لابس
        // نفس الـlabel «آجل» — فبنستثنيه بالـidentifier.
        let payPicker = app.buttons["buy.payMode"].firstMatch
        XCTAssertTrue(payPicker.waitForExistence(timeout: 20), "picker الدفع مش في الفورم")
        // ٢٨٩د: التطبيق بقى بيخلي الصف كله يتداس، فالتست بيدوس في **نص الصف** بالظبط زي ما
        // كان في #411/#413. لو الصف رجع يتداس من القيمة بس، التست يفشل هنا بدل ما يلف على العيب.
        payPicker.tap()
        let dueOption = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@",
                                                         "آجل", "buy.period")).firstMatch
        let dueMenuItem = app.menuItems.matching(NSPredicate(format: "label == %@", "آجل")).firstMatch
        var due = dueOption
        if !dueOption.waitForExistence(timeout: 10), dueMenuItem.waitForExistence(timeout: 2) {
            // على iOS 26 القايمة بتطلع أحيانًا كـmenuItem مش كـbutton — الاتنين مقبولين
            due = dueMenuItem
        }
        XCTAssertTrue(due.exists,
                      "قايمة الدفع مافتحتش من نص الصف — الـpicker لسه «\(payPicker.label)»")
        due.tap()
        let switchBy = Date().addingTimeInterval(10)
        while Date() < switchBy && !payPicker.label.contains("آجل") {
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTAssertTrue(payPicker.label.contains("آجل"), "اختيار «آجل» ما اشتغلش: «\(payPicker.label)»")
        fill(app.textFields["buy.who"], "تاجر الخضار", "buy.who")

        let save = app.buttons["buy.save"]
        guard save.waitForExistence(timeout: 20) else {
            XCTFail("زر الحفظ مش في الفورم"); return
        }
        save.tap()

        let tea = app.staticTexts["شاي"].firstMatch
        XCTAssertTrue(tea.waitForExistence(timeout: 40), "الشراء اللي اتسجل مش ظاهر في السجل")
        // الشريط الأصفر على الكارت بيكتب «آجل <المتبقي> لـ <المورد>» — ده الصف بتاعنا بالاسم،
        // مش أي «آجل» على الشاشة (فلتر السجل لابس نفس الكلمة)
        let owedBand = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@",
                                                           "آجل", "تاجر الخضار")).firstMatch
        XCTAssertTrue(owedBand.waitForExistence(timeout: 10),
                      "الصف اتسجل مدفوع مش آجل — مفيش شريط «آجل … لـ تاجر الخضار»")

        // ٢) الحذف من الزر الظاهر على الكارت (شاي هو أول كارت: النهاردة)
        let trash = app.buttons["buy.row.delete"].firstMatch
        guard trash.waitForExistence(timeout: 20) else {
            XCTFail("زر الحذف الظاهر مش على الكارت"); return
        }
        XCTAssertTrue(trash.isHittable, "زر الحذف مش بيتلمس")
        trash.tap()
        let confirm = app.buttons["احذف"].firstMatch
        guard confirm.waitForExistence(timeout: 20) else {
            XCTFail("تأكيد الحذف ماطلعش"); return
        }
        confirm.tap()

        let alert = app.alerts.firstMatch
        if alert.waitForExistence(timeout: 5) {
            let said = alert.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
            XCTFail("الحذف اترفض: «\(said)» — الصف ده المفروض يعدّي الحارس")
            return
        }
        XCTAssertTrue(tea.waitForNonExistence(timeout: 20),
                      "الصف لسه في المشتريات بعد التأكيد — الحذف ما اتنفذش")

        // ٣) الصف في السلة
        guard app.tapTab("الرئيسية") else {
            XCTFail("تاب الرئيسية مش ظاهر"); return
        }
        let trashTile = app.buttons["home.trash"]
        for _ in 0..<8 where !(trashTile.exists && trashTile.isHittable) {
            app.swipeUp()
        }
        guard trashTile.waitForExistence(timeout: 20) else {
            XCTFail("مربع «سلة المحذوفات» مش موجود في الرئيسية"); return
        }
        trashTile.tap()

        XCTAssertTrue(app.staticTexts["شاي"].firstMatch.waitForExistence(timeout: 30),
                      "الصف مش في السلة بعد الحذف")
        let restore = app.buttons["trash.restore"].firstMatch
        guard restore.waitForExistence(timeout: 20) else {
            XCTFail("زر الاسترجاع مش في السلة"); return
        }
        restore.tap()

        // ٤) رجع في المشتريات بنفس قيمته
        guard app.tapTab("المشتريات") else {
            XCTFail("تاب المشتريات مش ظاهر"); return
        }
        XCTAssertTrue(app.staticTexts["شاي"].firstMatch.waitForExistence(timeout: 30),
                      "الصف مارجعش للمشتريات بعد الاسترجاع")
        XCTAssertTrue(app.staticTexts["150"].firstMatch.exists
                        || app.staticTexts["١٥٠"].firstMatch.exists,
                      "الصف رجع من غير قيمته (١٥٠)")
    }
}
