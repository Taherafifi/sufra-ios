import XCTest

/// الأزرار اللي في صف واحد جوه List — كل واحد فيهم كان معرّض إن الصف يبلع دوسة.
///
/// The rule these guard: a row that holds more than one button must give each one its own tap
/// target. `.buttonStyle(.plain)` inside a list row does not, and a button that looks alive and
/// does nothing is worse than a button that is not there. Every case here presses the control and
/// checks the thing it was supposed to do, not that the control exists.
final class P6RowButtonsUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch() throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode")
            return app
        }
        return app
    }

    /// السلة في الديمو بتبقى فاضية، فالتست كان بيتخطى (السبب بالحرف في لوج #418: «السلة فاضية
    /// في الديمو، فمفيش صف يتمسح نهائي»). دلوقتي بيعمل الصف بنفسه: شراء مدفوع من الفورم، وحذفه
    /// من الكارت — الحذف بيكتب سطر في السلة، وبعد كده بيتشال نهائي. مفيش تخطي تاني.
    private func makeATrashRow(_ app: XCUIApplication) {
        guard app.tapTab("المشتريات") else { XCTFail("تاب المشتريات مش ظاهر"); return }
        let add = app.buttons["buy.add"]
        guard add.waitForExistence(timeout: 30) else { XCTFail("زر الإضافة مش في المشتريات"); return }
        add.tap()
        for (id, text) in [("buy.item", "سكر"), ("buy.qty", "1"), ("buy.totalField", "40")] {
            let field = app.textFields[id]
            XCTAssertTrue(field.waitForExistence(timeout: 20), "الحقل \(id) ماظهرش في الفورم")
            guard field.exists else { return }
            field.tap()
            field.typeText(text)
        }
        // «الدفع» لازم يبقى «آجل». الفورم بيفتح على «مدفوع كله» (`BuyDraft.mode = "c"`)، والمشتريات
        // اللي اتدفع عليها فلوس **ما بتتمسحش بالتصميم** — `PurchaseDeleteGuard.refusal` بيرفض بجملة
        // والسطر بيفضل. ده اللي كان بيفشّل التست: كان بيعمل صف مدفوع ويستنى الحذف ينفّذ.
        let pay = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "الدفع")).firstMatch
        guard pay.waitForExistence(timeout: 20) else {
            XCTFail("صف «الدفع» مش في فورم الشراء"); return
        }
        pay.tap()
        let credit = app.buttons["buy.mode.d"]
        guard credit.waitForExistence(timeout: 10) else {
            XCTFail("خيار «آجل» مافتحش من صف «الدفع»"); return
        }
        credit.tap()
        // «آجل» بلا مورد بيترفض: `AppModelPurchases.swift:79` — `paid < total && who.isEmpty`
        // بيرجّع «اختار المورد (آجل) أو اكتب اسمه» والصفحة ما بتتقفلش.
        let supplier = app.textFields["buy.who"]
        guard supplier.waitForExistence(timeout: 20) else {
            XCTFail("خانة المورد ماظهرتش بعد اختيار «آجل»"); return
        }
        supplier.tap()
        supplier.typeText("مورد ديمو")
        let save = app.buttons["buy.save"]
        guard save.waitForExistence(timeout: 20) else { XCTFail("زر الحفظ مش في الفورم"); return }
        save.tap()
        XCTAssertTrue(app.staticTexts["سكر"].firstMatch.waitForExistence(timeout: 40),
                      "الشراء اللي اتسجل مش ظاهر في السجل")
        let del = app.buttons["buy.row.delete"].firstMatch
        guard del.waitForExistence(timeout: 20) else { XCTFail("زر الحذف مش على الكارت"); return }
        del.tap()
        let confirm = app.buttons["احذف"].firstMatch
        guard confirm.waitForExistence(timeout: 20) else { XCTFail("تأكيد الحذف ماطلعش"); return }
        confirm.tap()
        XCTAssertTrue(app.staticTexts["سكر"].firstMatch.waitForNonExistence(timeout: 20),
                      "الصف فضل في المشتريات — الحذف ما اتنفذش")
        guard app.tapTab("الرئيسية") else { XCTFail("تاب الرئيسية مش ظاهر"); return }
    }

    func testTrashPurgeTakesTheRowOut() throws {
        let app = try launch()
        makeATrashRow(app)
        // السلة مش صف في المزيد: زرار في الرئيسية (home.trash)
        let trash = app.buttons["home.trash"]
        for _ in 0..<8 where !(trash.exists && trash.isHittable) {
            app.swipeUp()
        }
        guard trash.waitForExistence(timeout: 30) else {
            XCTFail("زرار سلة المحذوفات مش على الرئيسية"); return
        }
        trash.tap()

        let purge = app.buttons["trash.purge"].firstMatch
        guard purge.waitForExistence(timeout: 30) else {
            XCTFail("الحذف ماكتبش سطر في السلة — الصف اللي عملناه مش في السلة"); return
        }
        let before = app.buttons.matching(identifier: "trash.purge").count
        XCTAssertTrue(purge.isHittable, "«حذف نهائي» ظاهر ومش بيتلمس")
        purge.tap()

        // أزرار `confirmationDialog` في SwiftUI مش بتاخد معرّف، والاسم «حذف نهائي» موجود في زرار
        // الصف كمان — فالسؤال بيتلاقى جوّه الـsheet أو الـalert بالنص، مش بالمعرّف.
        var confirm = app.sheets.buttons["احذف نهائي"].firstMatch
        if !confirm.waitForExistence(timeout: 5) {
            confirm = app.alerts.buttons["احذف نهائي"].firstMatch
        }
        XCTAssertTrue(confirm.waitForExistence(timeout: 10), "«حذف نهائي» ماسألش الأول")
        confirm.tap()

        let fewer = expectation(for: NSPredicate(format: "count == %d", before - 1),
                                evaluatedWith: app.buttons.matching(identifier: "trash.purge"))
        wait(for: [fewer], timeout: 30)
        XCTAssertEqual(app.buttons.matching(identifier: "trash.purge").count, before - 1,
                       "«حذف نهائي» اتداس والصف فضل")
    }

    func testSupplierSettleOpensTheSheet() throws {
        let app = try launch()
        guard app.tapTab("المزيد") else { XCTFail("المزيد tab never appeared"); return }
        try app.openMoreRow("more.suppliers", title: "الموردين والعهد")

        let settle = app.buttons["سداد"].firstMatch
        guard settle.waitForExistence(timeout: 30) else {
            throw XCTSkip("مفيش مورد عليه متبقي في الديمو")
        }
        settle.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 15),
                      "«سداد» اتداس وشيت السداد مافتحش")
    }
}
