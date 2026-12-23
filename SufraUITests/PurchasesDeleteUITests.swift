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

    /// يكتب في حقل فاضي في الفورم. الفورم بيفتح على حقول فاضية، فالكتابة على طول.
    private func fill(_ field: XCUIElement, _ text: String) {
        guard field.waitForExistence(timeout: 20) else { return }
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
        fill(app.textFields["buy.item"], "شاي")
        fill(app.textFields["buy.qty"], "2")
        fill(app.textFields["buy.totalField"], "150")

        // الدفع: «آجل» — من غير كده الصف مدفوع والحارس بيرفض حذفه.
        // «آجل» موجود كمان في فلتر السجل ورا الشيت، فبندوس على اللي بيتلمس بس.
        // القايمة المنسدلة بتعرض الخيارات بـlabel مش بـidentifier — البحث بالـidentifier
        // ما كانش بيلاقي حاجة، فالشراء اتسجل «مدفوع كله» والحارس رفض حذفه
        let payPicker = app.buttons["buy.payMode"].firstMatch
        if payPicker.waitForExistence(timeout: 10) { payPicker.tap() }
        let options = app.buttons.matching(NSPredicate(format: "label == %@", "آجل"))
            .allElementsBoundByIndex
        if let hittable = options.first(where: { $0.isHittable }) { hittable.tap() }
        XCTAssertFalse(payPicker.label.contains("مدفوع كله") && payPicker.label.contains("آجل"),
                       "اختيار «آجل» ما اشتغلش: «\(payPicker.label)»")
        fill(app.textFields["buy.who"], "تاجر الخضار")

        let save = app.buttons["buy.save"]
        guard save.waitForExistence(timeout: 20) else {
            XCTFail("زر الحفظ مش في الفورم"); return
        }
        save.tap()

        let tea = app.staticTexts["شاي"].firstMatch
        XCTAssertTrue(tea.waitForExistence(timeout: 40), "الشراء اللي اتسجل مش ظاهر في السجل")
        // الصف لازم يبقى «آجل»: المدفوع بالكامل بيرفضه حارس السداد، والفشل هنا معناه إن
        // اختيار الدفع في الفورم ما اشتغلش — مش إن الحذف بايظ
        XCTAssertTrue(app.staticTexts["آجل"].firstMatch.exists,
                      "الصف اتسجل مدفوع مش آجل — اختيار الدفع في الفورم ما اشتغلش")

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
