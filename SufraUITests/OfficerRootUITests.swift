import XCTest

/// ١١٧ — صفحة الضابط: الصفحة حاوية بتوصل لجواها، والخروج موجود في الحالتين.
///
/// The screen carried `officer.root` without `children: .contain`, so the page read as one opaque
/// element and nothing inside it could be reached by an accessibility query. The branch that says
/// «حسابك مش مربوط بضابط في الكتيبة» had no identifier on its exit button at all, which is the
/// branch that needs one most.
final class OfficerRootUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launch(unlinked: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "officer"
        if unlinked { app.launchEnvironment["SUFRA_DEMO_UNLINKED"] = "1" }
        return app
    }

    func test117TheOfficerPageIsAContainerAndCarriesAnExit() throws {
        let app = launch(unlinked: false)
        app.launch()
        let root = app.otherElements["officer.root"]
        XCTAssertTrue(root.waitForExistence(timeout: 120),
                      "صفحة الضابط مش حاوية باسم officer.root — الشاشة كلها عنصر واحد")
        // جوّاها حاجة: الحاوية اللي بتوصل لجواها، مش عنصر مصمت
        XCTAssertGreaterThan(root.descendants(matching: .any).count, 0,
                             "officer.root موجود ومفيش حاجة جوّاه تتقري")
        let exit = app.buttons["officer.signout"]
        XCTAssertTrue(exit.waitForExistence(timeout: 20), "زرار الخروج مش في صفحة الضابط")
        XCTAssertTrue(exit.isHittable, "زرار الخروج موجود ومش بيتلمس")
    }

    /// ١١٧ الأساسي: الصفحة بتوّري حسابه هو — اسمه اللي في الترحيب، ورصيده، والتلات تابات
    /// بتتبدل لشاشاتها. الحاوية والخروج كانوا متغطيين، والصفحة نفسها لأ.
    func test117TheOfficerPageShowsHisOwnAccount() throws {
        let app = launch(unlinked: false)
        app.launch()
        let root = app.otherElements["officer.root"]
        XCTAssertTrue(root.waitForExistence(timeout: 120), "صفحة الضابط مافتحتش")

        // اسم الضابط اللي الرقم بيشاور عليه (o1 في الديمو)، مش اسم الحساب
        XCTAssertTrue(app.staticTexts["أهلاً محمود"].firstMatch.waitForExistence(timeout: 30),
                      "الترحيب مابيقولش اسم الضابط اللي الحساب مربوط بيه")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "officer.balance").firstMatch.exists,
                      "الرصيد مش على الصفحة")
        XCTAssertTrue(app.buttons["الحساب"].firstMatch.exists, "تاب «الحساب» مش في الشريط")

        // التلات تابات: كل واحدة بتفتح شاشتها، والرجوع للحساب بيرجّع كارت الحساب
        app.buttons["كشفي"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "officer.statement").firstMatch
                        .waitForExistence(timeout: 20), "تاب «كشفي» مافتحش الكشف")
        app.buttons["سداد"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "officer.payments").firstMatch
                        .waitForExistence(timeout: 20), "تاب «سداد» مافتحش السداد")
        app.buttons["الحساب"].firstMatch.tap()
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: "officer.payments").firstMatch.exists,
                       "الرجوع لـ«الحساب» ماقفلش شاشة السداد")
    }

    func test117TheUnlinkedAccountCanStillGetOut() throws {
        let app = launch(unlinked: true)
        app.launch()
        XCTAssertTrue(app.staticTexts["حسابك مش مربوط بضابط في الكتيبة."].waitForExistence(timeout: 120),
                      "حساب مش مربوط مادخلش فرعه")
        let exit = app.buttons["officer.signout"]
        XCTAssertTrue(exit.waitForExistence(timeout: 20),
                      "فرع «مش مربوط» مالوش زرار خروج بمعرّف — الحساب ده هو اللي محتاج يخرج")
        XCTAssertTrue(exit.isHittable, "زرار الخروج في فرع «مش مربوط» مش بيتلمس")
        exit.tap()
        XCTAssertTrue(app.otherElements["signin.root"].waitForExistence(timeout: 30),
                      "الخروج مارجّعش لشاشة الدخول")
    }
}
