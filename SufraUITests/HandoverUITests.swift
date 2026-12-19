import XCTest

/// تسليم الميس على الشاشة: اللي سلّم بيطلع من شاشات المدير من غير ما يقفل التطبيق ويفتحه.
///
/// العقبة اللي البند ده بيقفلها: الدور متخزّن في الموديل، ومفيش حاجة بتقرا الصف تاني لما التطبيق
/// يرجع من الخلفية — فلو السيرفر نقل الدور وما حدش قرا الصف، اللي سلّم بيفضل شايف شاشات المدير
/// بصلاحيات ما بقتش له.
///
/// **حدود الدليل:** الديمو مفيش فيه سيرفر، فالنقل بيحصل في الموديل. التست ده بيثبت إن **الشاشة
/// بتتغيّر لما الدور يتغيّر**، مش إن السيرفر نقل الدور — ده اللي الـ١١ تحقّق على الاستيجينج بيثبتوه.
final class HandoverUITests: XCTestCase {

    private func launch(handedOver: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        if handedOver { app.launchEnvironment["SUFRA_DEMO_HANDOVER"] = "1" }
        app.launch()
        return app
    }

    /// ١) بعد التسليم: شاشة الضابط، ومفيش تاب الرئيسية، والجملة اللي بتقول اللي حصل ظاهرة.
    func testTheOwnerWhoHandsOverLandsOnTheOfficersScreens() {
        let app = launch(handedOver: true)
        XCTAssertTrue(app.otherElements["officer.root"].waitForExistence(timeout: 25)
                      || app.buttons["officer.signout"].waitForExistence(timeout: 5),
                      "شاشة الضابط مش ظاهرة بعد التسليم")
        XCTAssertFalse(app.staticTexts["الرئيسية"].exists,
                       "اللي سلّم لسه شايف تاب الرئيسية — دي شاشة مدير")
        XCTAssertTrue(app.staticTexts[HandoverDoneText.notice].waitForExistence(timeout: 10)
                      || app.otherElements["root.notice"].exists,
                      "مفيش جملة بتقول إن التسليم تم")
    }

    /// ٢) الشاهد: نفس البناء من غير التسليم بيفضل على شاشات المدير، فالتغيير هو اللي عمل الفرق.
    func testTheSameBuildWithoutTheHandoverStaysOnTheManagersScreens() {
        let app = launch(handedOver: false)
        XCTAssertTrue(app.staticTexts["الرئيسية"].waitForExistence(timeout: 25),
                      "المالك النشط ما وصلش لشاشاته")
    }
}

/// نفس جملة `Handover.doneNotice`، مكتوبة هنا لأن ملفات التطبيق مش متاحة للتست بتاع الشاشة.
enum HandoverDoneText {
    static let notice = "الميس اتسلّم، والمسؤولية بقت على اللي استلم. انت دلوقتي ضابط عادي، والنواب زي ما هما."
}
