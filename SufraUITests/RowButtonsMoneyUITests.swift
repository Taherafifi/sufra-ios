import XCTest

/// الأزرار الخمسة الأخطر اللي في صفوف — كل تست بيدوس الزرار ويتأكد إن اللي وراه فتح فعلًا.
///
/// الترتيب بترتيب الخطورة اللي اتقرر: الفلوس (دفع · تصفية · كشف)، وبعدها حذف الحساب، وبعدها
/// الفراغ النهائي (تفريغ السلة). التلاتة الأولى في **صف واحد** على شاشة الحساب، وده بالظبط
/// الشكل اللي الصف بيلفّه ويبلع الدوسة فيه: `buttonStyle` عادي على أكتر من زرار في صف List
/// بيخلي الصف هو اللي ياخد اللمسة، فالزرار يبان حي وميعملش حاجة (البند ٢٧٧). كل واحد هنا
/// بقى `.borderless` وله اسم، والتست بيدوسه بالاسم.
///
/// مفيش سكيب: لو زرار مش موجود أو مش موصول، ده فشل باسمه مش سطر في اللوج.
final class RowButtonsMoneyUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - الإقلاع

    /// الدور `owner`: صفحة الضابط في الديمو (`officer.root`) مالهاش المزيد أصلًا، فالخصوصية
    /// والسلة مش موصولين منها. أي متغير زيادة بيتحط على الإقلاع (`SUFRA_DEMO_TRASH` ...).
    private func launch(_ extra: [String: String] = [:]) throws -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        for (k, v) in extra { app.launchEnvironment[k] = v }
        app.launch()
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else {
            XCTFail("الرئيسية did not render in demo mode")
            return app
        }
        return app
    }

    /// المزيد → الحساب، والصبر على أول صف قبل أي سحبة.
    ///
    /// ران #٢٦٥: `testSupplierSettleOpensTheSheet` مشي على المزيد قبل ما القايمة ترسم، رجع `nil`
    /// من غير ولا سطر `UITEST-ROW`، والتست فشل بـ«has no row» والصف كان على الشاشة. الحراسة
    /// هنا إن صف معروف في المزيد يبان الأول، وبعدها بس نبدأ المشي.
    private func openAccounts(_ app: XCUIApplication) throws {
        guard app.tapTab("المزيد") else {
            XCTFail("المزيد tab never appeared")
            return
        }
        // أول صف في المزيد مش `more.account` — ده في قسم تحت خالص ومش بيتحط في الشجرة غير لما
        // القايمة توصله. الأول هو `more.officers` (ران #٢٦٦: الحراسة على صف تحت فشلت والصفوف
        // الأولى كانت على الشاشة).
        guard app.buttons["more.officers"].firstMatch.waitForExistence(timeout: 60) else {
            XCTFail("المزيد ماعرضش ولا صف بعد ٦٠ ثانية — \(onScreen(app))")
            return
        }
        try app.openMoreRow("more.accounts", title: "الحساب")
        // صف الضابط الأول لازم يكون مرسوم قبل أي قياس إطار
        guard app.buttons["accounts.pay"].firstMatch.waitForExistence(timeout: 30) else {
            XCTFail("شاشة الحساب مافيهاش صف ضابط بزرار «دفع» — \(onScreen(app))")
            return
        }
    }

    // MARK: - الدوس

    /// بيدوس عنصر بنُقطة جوّه الشاشة (مش `isHittable`، اللي بتكدب تحت الشريطين)، ويرجّع
    /// `false` ومعاه سبب الفشل لو مالوش نُقطة تتداس.
    @discardableResult
    private func press(_ element: XCUIElement, id: String, in app: XCUIApplication,
                       file: StaticString = #filePath, line: UInt = #line) -> Bool {
        guard element.waitForExistence(timeout: 30) else {
            XCTFail("«\(id)» مش على الشاشة أصلًا — \(onScreen(app))", file: file, line: line)
            return false
        }
        guard let target = app.moreRowTarget(element, id: id) else {
            XCTFail("«\(id)» موجود وإطاره \(element.frame) ومفيش نُقطة منه جوّه الشاشة",
                    file: file, line: line)
            return false
        }
        app.tapMoreRow(target)
        return true
    }

    /// اللي على الشاشة بالاسم، للفشل: الشريط اللي فوق والأزرار اللي ليها identifier.
    private func onScreen(_ app: XCUIApplication) -> String {
        let bars = app.navigationBars.allElementsBoundByIndex
            .map { $0.identifier.isEmpty ? "(بلا اسم)" : $0.identifier }
            .joined(separator: " + ")
        let buttons = app.buttons.allElementsBoundByIndex
            .map { $0.identifier }
            .filter { !$0.isEmpty }
            .prefix(16)
            .joined(separator: ",")
        return "bars: [\(bars)] | buttons: [\(buttons)]"
    }

    /// أي عنصر في الشجرة بالـidentifier، بغض النظر عن نوعه.
    private func any(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    // MARK: - ١) دفع — فلوس، بيفتح مسار كتابة

    func testThePayButtonOnAnOfficerRowOpensThePaySheet() throws {
        let app = try launch()
        try openAccounts(app)

        let pay = app.buttons["accounts.pay"].firstMatch
        guard press(pay, id: "accounts.pay", in: app) else { return }

        XCTAssertTrue(app.navigationBars["دفع"].waitForExistence(timeout: 20),
                      "«دفع» اتداس وشيت الدفع مافتحش — \(onScreen(app))")
        XCTAssertTrue(any("accounts.pay.amount", in: app).waitForExistence(timeout: 10),
                      "شيت الدفع فتح من غير خانة المبلغ — \(onScreen(app))")
    }

    // MARK: - ٢) تصفية — أخطر واحد

    func testTheSettleButtonOnAnOfficerRowOpensTheSettleSheet() throws {
        let app = try launch()
        try openAccounts(app)

        let settle = app.buttons["accounts.settle"].firstMatch
        guard press(settle, id: "accounts.settle", in: app) else { return }

        XCTAssertTrue(app.navigationBars["تصفية"].waitForExistence(timeout: 20),
                      "«تصفية» اتداس وشيت التصفية مافتحش — \(onScreen(app))")
        // الشيت بيحمل أرقامه بأسماء `settle.*`: الصافي أو «اتقفل» أو الحركة
        let inside = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "settle.")).firstMatch
        XCTAssertTrue(inside.waitForExistence(timeout: 10),
                      "شيت التصفية فتح من غير ولا رقم — \(onScreen(app))")
    }

    // MARK: - ٣) كشف — فلوس، قراءة

    func testTheStatementButtonOnAnOfficerRowOpensHisStatement() throws {
        let app = try launch()
        try openAccounts(app)

        let statement = app.buttons["accounts.statement"].firstMatch
        guard press(statement, id: "accounts.statement", in: app) else { return }

        // عنوان الكشف بيحمل اسم الضابط: «كشف محمود»
        let bar = app.navigationBars
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "كشف")).firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 20),
                      "«كشف» اتداس وكشف الضابط مافتحش — \(onScreen(app))")
    }

    // MARK: - ٤) احذف حسابي — حذف حساب

    func testTheDeleteAccountButtonAsksBeforeItDeletes() throws {
        // المسؤول اللي في كتيبة فيها أعضاء الزرار بيختفي عنده بالتصميم
        // (`AccountDeletion.ownerBlocked`). الديمو بيحمّل ٣ أعضاء، فالمتغير بيخلي الكتيبة من
        // واحد — عشان التست يدوس الزرار نفسه، مش يقرا رسالة الرفض.
        let app = try launch(["SUFRA_DEMO_SOLO": "1"])
        guard app.tapTab("المزيد") else {
            XCTFail("المزيد tab never appeared")
            return
        }
        guard app.buttons["more.officers"].firstMatch.waitForExistence(timeout: 60) else {
            XCTFail("المزيد ماعرضش ولا صف بعد ٦٠ ثانية — \(onScreen(app))")
            return
        }
        try app.openMoreRow("more.privacy", title: "الخصوصية")

        let delete = app.buttons["privacy.delete"].firstMatch
        guard press(delete, id: "privacy.delete", in: app) else { return }

        // **التأكيد قسم في الصفحة، مش `alert`** (قرار طاهر بعد تشخيص #531: التنبيه بخانة
        // كتابة والكيبورد فوقه بيبلع دوسة الزرار، فالتأكيد بقى صفوف على الشاشة).
        let field = app.textFields["privacy.deleteWord"]
        XCTAssertTrue(field.waitForExistence(timeout: 20),
                      "«حذف حسابي» اتداس والتأكيد مافتحش — \(onScreen(app))")
        XCTAssertTrue(app.staticTexts["حذف الحساب نهائي ومفيش رجوع"].exists,
                      "التأكيد فتح بعنوان تاني — \(onScreen(app))")
        let cancel = app.buttons["privacy.deleteCancel"]
        XCTAssertTrue(cancel.exists, "التأكيد فتح من غير زرار «إلغاء» — \(onScreen(app))")
        // مفيش حذف في التست: بنقفل وخلاص
        cancel.tap()
        XCTAssertFalse(app.textFields["privacy.deleteWord"].waitForExistence(timeout: 5),
                       "«إلغاء» اتداس والتأكيد فضل مفتوح")
    }

    // MARK: - ٥) فرّغها — الفراغ النهائي

    func testEmptyingTheTrashAsksFirstAndThenEmpties() throws {
        // «تفريغ السلة» جوّه فرع «فيها حاجة»: على سلة فاضية الزرار مش موجود أصلًا
        let app = try launch(["SUFRA_DEMO_TRASH": "1"])

        let trash = app.buttons["home.trash"]
        guard trash.waitForExistence(timeout: 60) else {
            XCTFail("زرار سلة المحذوفات مش على الرئيسية — \(onScreen(app))")
            return
        }
        trash.tap()

        let empty = app.buttons["trash.empty"].firstMatch
        guard press(empty, id: "trash.empty", in: app) else { return }

        // التأكيد بيحمل زرار «فرّغها»: وجوده هو الدليل إن «تفريغ السلة» وصلت
        let go = app.buttons["فرّغها"]
        XCTAssertTrue(go.waitForExistence(timeout: 20),
                      "«تفريغ السلة» اتداس والتأكيد مافتحش — \(onScreen(app))")
        go.tap()

        XCTAssertFalse(app.buttons["فرّغها"].waitForExistence(timeout: 10),
                       "«فرّغها» اتداس والتأكيد فضل مفتوح — \(onScreen(app))")
        XCTAssertTrue(app.staticTexts["السلة فاضية."].waitForExistence(timeout: 20),
                      "بعد التفريغ السلة مابقتش فاضية أو الشاشة مارجعتش — \(onScreen(app))")
    }
}
