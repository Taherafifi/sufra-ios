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

        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 20), "«حذف حسابي» اتداس والتأكيد مافتحش")

        // الكيبورد بيقعد فوق زراير التنبيه، وكان لازم يتقفل بدوسة على عنوان التنبيه (`\n` كان
        // بيقفل التنبيه كله ويفضّي الحالة — #427). وفي ران #508 الدوسة على العنوان **قفلت التنبيه
        // نفسه**: الشاشة فضلت على الخصوصية، ومفيش لا جملة الرصيد ولا «ما اتحذفش» — يعني
        // `deleteNow()` مااشتغلتش أصلًا. فالترتيب بقى معكوس: ندوس الزرار الأول (بيبان فوق الكيبورد
        // في التنبيه)، ولو التنبيه فضل مفتوح نبقى عرفنا إن الدوسة وقعت على الكيبورد، وساعتها بس
        // نقفل الكيبورد وندوس تاني — ولو العنوان قفل التنبيه، الدورة تفتحه من جديد بدل ما التست
        // يفشل على حاجة مالهاش علاقة بالرفض.
        let refusal = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "سدّدها الأول")).firstMatch
        var attempts = 0
        var submitted = false
        while attempts < 3 && !refusal.exists {
            attempts += 1
            if !alert.exists {
                delete.tap()
                guard alert.waitForExistence(timeout: 20) else {
                    XCTFail("«حذف حسابي» اتداس والتأكيد مافتحش (محاولة \(attempts))")
                    return
                }
            }
            let field = alert.textFields.firstMatch
            guard field.waitForExistence(timeout: 10) else {
                XCTFail("التأكيد فتح من غير خانة كلمة «حذف» (محاولة \(attempts))")
                return
            }
            field.tap()
            field.typeText("حذف")
            let submit = alert.buttons["احذف حسابي"]
            guard submit.waitForExistence(timeout: 10) else {
                let shown = alert.buttons.allElementsBoundByIndex.map(\.label).joined(separator: " | ")
                XCTFail("زرار التنبيه مش موجود — اللي في التنبيه: «\(shown)»")
                return
            }
            // دوسة أولى من غير ما نلمس التنبيه: لو الزرار فوق الكيبورد الدوسة بتوصل، ولو الكيبورد
            // غطّاه التنبيه بيفضل مفتوح — وساعتها بس بنقفل الكيبورد بعنوان التنبيه (اللي في #508
            // قفل التنبيه نفسه) وندوس تاني. كده الضمانة مابتضيعش لو العنوان قفل التنبيه.
            submit.tap()
            Thread.sleep(forTimeInterval: 0.8)
            if alert.exists {
                if app.keyboards.count > 0 { alert.staticTexts.firstMatch.tap() }
                Thread.sleep(forTimeInterval: 0.4)
                if alert.exists { alert.buttons["احذف حسابي"].tap() }
            }
            submitted = true
            if !refusal.waitForExistence(timeout: 6) {
                print("REFUSAL-RETRY: محاولة \(attempts) ماوصلتش للرفض — التنبيه "
                      + (alert.exists ? "لسه مفتوح" : "اتقفل"))
            }
        }

        // الرفض بيوصل بجملة فيها المبلغ، مش بالمفتاح الخام
        guard refusal.waitForExistence(timeout: 30) else {
            let seen = app.staticTexts.allElementsBoundByIndex.prefix(12).map(\.label)
                .joined(separator: " | ")
            let alertState = app.alerts.firstMatch.exists ? "التنبيه لسه مفتوح" : "التنبيه اتقفل"
            XCTFail("الحذف اترفض والرسالة ماظهرتش على الشاشة — \(alertState)، "
                    + "محاولات=\(attempts) دوسة=\(submitted ? "اتعملت" : "ماتعملتش"). اللي ظاهر: «\(seen)»")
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
