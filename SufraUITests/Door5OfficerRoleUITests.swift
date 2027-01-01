import XCTest

/// باب ٥ — شاشة الضابط لما الدور يبقى `officer`.
///
/// الديمو العادي بيفتح **مالك** (`SUFRA_DEMO_ROLE` الافتراضي في `AppModel.enterDemo`)، فالشاشة دي
/// مش بتتفتح في حالة الديمو. `enterDemo` بيقرا `SUFRA_DEMO_ROLE`، فالتست بيشغّل نفس البناء بدور
/// ضابط — مفيش أي تعديل على الديمو نفسه ولا على `DemoData`.
///
/// الفرع التاني (حساب ضابط مش مربوط بصف) بياخد `SUFRA_DEMO_UNLINKED=1` كمان: `enterDemo` بيشيل
/// `officerRef` من العضو، و`OfficerView` بيقع على فرع «مش مربوط».
///
/// البنود اللي بيتثبتها (أرقام السطور من `Sufra/OfficerView.swift` و`OfficerPayView.swift`):
/// :97 «حسابي» · :128 «جنيه» · :36 «خروج» (الفرع المربوط)
/// :48 «حسابك مش مربوط بضابط في الكتيبة.» · :51 «تحديث» · :57 «خروج» (فرع مش مربوط)
/// :55 «المبلغ» · :102 «إلغاء» (تاب السداد)
final class Door5OfficerRoleUITests: XCTestCase {

    private func launch(unlinked: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "officer"
        if unlinked { app.launchEnvironment["SUFRA_DEMO_UNLINKED"] = "1" }
        app.launch()
        return app
    }

    /// الضابط المربوط: صفحته بعنوانها، ورقم حسابه وجنبه «جنيه»، والخروج في آخر الصفحة.
    func testTheLinkedOfficerPageRecordsItsTitleCurrencyAndSignOut() {
        let app = launch()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "officer.root").firstMatch
                        .waitForExistence(timeout: 120),
                      "صفحة الضابط مافتحتش — الدور `officer` مش واصل")
        door5Record(app, .nav, "حسابي", file: "OfficerView.swift", line: 97)
        door5Record(app, .text, "جنيه", file: "OfficerView.swift", line: 128)
        door5Record(app, .button, "خروج", file: "OfficerView.swift", line: 36)
        door5Finish("صفحة الضابط")
    }

    /// الفرع اللي بيقول إن الحساب مش مربوط بصف ضابط: الجملة، وزرار «تحديث»، والخروج.
    ///
    /// «خروج» هنا `Text` جوّه `Button` (مش زرار بنص)، والزرار بياخد الليبل من النص — فالبند
    /// بيتسأل بـ`.any` على الليبل، وإلا بيتلاقى كزرار ويسقط كـstaticText.
    func testTheUnlinkedOfficerBranchRecordsItsLineRetryAndSignOut() {
        let app = launch(unlinked: true)
        XCTAssertTrue(app.staticTexts["حسابك مش مربوط بضابط في الكتيبة."].waitForExistence(timeout: 120),
                      "فرع «مش مربوط» مافتحش — `SUFRA_DEMO_UNLINKED` مش واصل")
        door5Record(app, .text, "حسابك مش مربوط بضابط في الكتيبة.", file: "OfficerView.swift", line: 48)
        door5Record(app, .button, "تحديث", file: "OfficerView.swift", line: 51)
        door5Record(app, .any, "خروج", file: "OfficerView.swift", line: 57)
        door5Finish("شاشة الضابط مش مربوط")
    }

    /// تاب «سداد»: خانة المبلغ، وزرار «إلغاء» في صف طلب معلّق.
    ///
    /// الطلب المعلّق في الديمو `9001` (`DemoData.paymentRequestsJSON`) وعليه `officer_ref = o1`،
    /// وعضو الديمو الضابط `officer_ref = o1`، فالصف بيظهر لصاحب الحساب ده.
    func testTheOfficerPayTabRecordsItsAmountFieldAndCancelButton() {
        let app = launch()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "officer.root").firstMatch
                        .waitForExistence(timeout: 120), "صفحة الضابط مافتحتش")
        guard app.buttons["سداد"].firstMatch.waitForExistence(timeout: 30) else {
            return XCTFail("تاب «سداد» مش في صفحة الضابط")
        }
        app.buttons["سداد"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "officer.payments").firstMatch
                        .waitForExistence(timeout: 30), "تاب «سداد» مافتحش شاشة السداد")
        door5Record(app, .text, "المبلغ", file: "OfficerPayView.swift", line: 55)
        door5Record(app, .button, "إلغاء", file: "OfficerPayView.swift", line: 102)
        door5Finish("سداد الضابط")
    }
}
