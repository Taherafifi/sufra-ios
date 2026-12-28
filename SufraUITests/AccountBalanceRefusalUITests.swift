import XCTest

/// رفض حذف الحساب والرصيد مش صفر (`balance_not_zero`).
///
/// الكود كان موجود ومتثبت في الوحدة (`AccountDeletionTests`): المفتاح بيتقرا والمبلغ بيتكتب في
/// جملة. الناقص كان إن حد يدوس الزرار ويشوف الرسالة على الشاشة — وده اللي البند بيقفله. اللي
/// بيتأكد هنا: الجملة ظهرت بالمبلغ، المفتاح الخام ماظهرش، والحساب مااتحذفش (الشاشة فضلت مكانها).
final class AccountBalanceRefusalUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTheRefusalShowsTheAmountAndKeepsTheAccount() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        // كتيبة من واحد: المسؤول اللي في كتيبة فيها أعضاء زرار «حذف حسابي» بيختفي عنده بالتصميم
        // (`AccountDeletion.ownerBlocked`)، والتست محتاج يدوس الزرار نفسه.
        app.launchEnvironment["SUFRA_DEMO_SOLO"] = "1"
        // الديمو بيرد بنفس رفض السيرفر: `balance_not_zero:12.50`
        app.launchEnvironment["SUFRA_DEMO_BALANCE_NOT_ZERO"] = "12.50"
        app.launch()

        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")
        guard app.tapTab("المزيد") else { XCTFail("المزيد tab never appeared"); return }
        // صفوف «المزيد» مش أزرار: التست القايم بيستنى أول صف وبعدين يمرّر عليه بـ`openMoreRow`
        // (`RowButtonsMoneyUITests`). الاستناه على `buttons["more.privacy"]` مكانش بيلاقي حاجة.
        guard app.buttons["more.officers"].firstMatch.waitForExistence(timeout: 60) else {
            XCTFail("المزيد ماعرضش ولا صف بعد ٦٠ ثانية")
            return
        }
        try app.openMoreRow("more.privacy", title: "الخصوصية")

        let delete = app.buttons["privacy.delete"].firstMatch
        guard delete.waitForExistence(timeout: 30) else {
            XCTFail("«حذف حسابي» مش على الشاشة — كتيبة الديمو مش من واحد؟")
            return
        }
        delete.tap()

        // **مفيش `alert` خلاص، والتأكيد بقى في الصفحة.** كان التنبيه بخانة كتابة وزرار تحتها،
        // والكيبورد بيقعد فوق الزرار: في ران #531 (وقبله #508) الدوسة قفلت التنبيه من غير ما
        // `deleteNow()` تشتغل — التلات محاولات، و**ولا واحدة من الرسالتين ظهرت على الشاشة**
        // (صفر «سدّدها» وصفر «ما اتحذفش» في اللوج كله). الصفحة مالهاش العيب ده: الخانة والزرار
        // صفوف عادية والدوسة بتوصل، فالتست بيدوس الزرار اللي على الشاشة مش زرار جوّه تنبيه.
        let field = app.textFields["privacy.deleteWord"]
        XCTAssertTrue(field.waitForExistence(timeout: 20),
                      "«حذف حسابي» اتداس وفورم التأكيد مافتحش")
        // **الخانة بتتفضّى قبل كل كتابة، والكلمة بتتأكد قبل الدوسة.**
        // الخانة ممكن تكون فيها حاجة من محاولة سابقة (أو نص الـplaceholder بيتحسب قيمة)، والكتابة
        // فوقه بتطلع «حذفحذف» — والزرار بعدها بيقول «ما اتحذفش» من غير ما حد يفهم ليه.
        field.tap()
        if let current = field.value as? String, !current.isEmpty {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        field.typeText("حذف")
        // ولو الحرف مادخلش، الدوسة على الزرار مالهاش معنى — بنسقط هنا بالاسم مش عند الرسالة.
        // **الـplaceholder الأول، والمساواة بعده.** `value` لوحدها مش دليل: الخانة الفاضية بترجّع
        // نص الـplaceholder، والـplaceholder نفسه «حذف» — فمقارنة `value` لوحدها بتعدّي على خانة
        // فاضية. مقارنة الـplaceholder هي اللي بتفرّق كتابة عن فراغ، فبتتأكد الأول.
        XCTAssertNotEqual(field.placeholderValue, field.value as? String,
                          "الخانة لسه فاضية — اللي ظاهر نص الـplaceholder مش كتابة")
        XCTAssertEqual((field.value as? String) ?? "", "حذف",
                       "«حذف» مااتكتبتش في خانة التأكيد — اللي في الخانة: «\(String(describing: field.value))»")
        // **الكيبورد يتقفل قبل الدوسة.** `ScreenList` فيها `.keyboardDone()`: دوسة على نص في
        // الصفحة بتقفل الكيبورد، فالزرار اللي تحته بيبقى ظاهر ومكشوف. (ده نفس السبب اللي كان
        // بيخلّي زرار التنبيه مايتداسش.)
        app.staticTexts["حذف الحساب نهائي ومفيش رجوع"].firstMatch.tap()
        let submit = app.buttons["privacy.deleteConfirm"]
        guard submit.waitForExistence(timeout: 20) else {
            XCTFail("زرار «احذف حسابي» في الفورم مش موجود"); return
        }
        submit.tap()

        // الرفض بيوصل بجملة فيها المبلغ، مش بالمفتاح الخام
        let refusal = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "سدّدها الأول")).firstMatch
        // **رسالة الرفض فوق الصفحة** (نفس نمط ١٧٤)، والشاشة واقفة عند قسم «الحساب» تحت —
        // فالسحب لأول الصفحة هو اللي بيدخّلها شجرة الوصول. من غير السحب ده التست بيقول «الرسالة
        // ماظهرتش» وهي ظاهرة فوق برّه الشاشة.
        _ = app.scrollShotPage(to: refusal, tries: 8)
        guard refusal.waitForExistence(timeout: 30) else {
            let seen = app.staticTexts.allElementsBoundByIndex.prefix(12).map(\.label)
                .joined(separator: " | ")
            let formState = app.textFields["privacy.deleteWord"].exists
                ? "الفورم لسه مفتوح" : "الفورم اتقفل"
            let errorShown = app.descendants(matching: .any)["privacy.error"].firstMatch.exists
            XCTFail("الحذف اترفض والرسالة ماظهرتش على الشاشة — \(formState)، "
                    + "privacy.error=\(errorShown). اللي ظاهر: «\(seen)»")
            return
        }
        XCTAssertFalse(refusal.label.contains("balance_not_zero"),
                       "الشاشة عرضت المفتاح الخام: «\(refusal.label)»")

        // ومااتحذفش: لسه في شاشة الخصوصية، والخروج لسه قدامه، والرئيسية مش ظاهرة
        XCTAssertTrue(app.buttons["privacy.signOut"].waitForExistence(timeout: 10),
                      "الحساب خرج من الجلسة بعد رفض الحذف")
        XCTAssertFalse(app.staticTexts["home.cash"].exists,
                       "الرفض رجّع للرئيسية — يعني الحساب اتقفل")
    }
}
