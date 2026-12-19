import XCTest

/// شاشة المفصول: مفيش بيانات كتيبة، والتلات أزرار، والتصدير بيقول الحقيقة بدل ما يدّعي نجاح.
///
/// الشاشة دي بتفتح لحساب `status = discharged`، وده مش بيحصل في الديمو العادي، فالبناء بياخد
/// `SUFRA_DEMO_DISCHARGED=1`.
final class DischargedExportTests: XCTestCase {

    private func launch(role: String, discharged: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = role
        if discharged { app.launchEnvironment["SUFRA_DEMO_DISCHARGED"] = "1" }
        app.launch()
        return app
    }

    /// ١) المفصول: شاشة الفصل، والتلات أزرار، ومفيش شاشات كتيبة.
    func testADischargedAccountGetsTheDischargeScreenAndNothingElse() {
        let app = launch(role: "owner", discharged: true)
        XCTAssertTrue(app.buttons["root.dischargedDownload"].waitForExistence(timeout: 20),
                      "زرار تنزيل البيانات مش ظاهر")
        XCTAssertTrue(app.buttons["root.dischargedJoin"].exists, "زرار الانضمام مش ظاهر")
        XCTAssertTrue(app.buttons["root.dischargedSignOut"].exists, "زرار الخروج مش ظاهر")
        XCTAssertFalse(app.buttons["root.noticeDismiss"].exists)
        XCTAssertFalse(app.staticTexts["الرئيسية"].exists,
                       "المفصول شاف تاب الرئيسية — دي شاشة كتيبة")
    }

    /// ٢) مالك نشط: الشاشة دي ما بتظهرش له، وشاشاته زي ما هي.
    func testAnActiveOwnerNeverSeesTheDischargeScreen() {
        let app = launch(role: "owner", discharged: false)
        XCTAssertTrue(app.staticTexts["الرئيسية"].waitForExistence(timeout: 20),
                      "المالك النشط ما وصلش لشاشاته")
        XCTAssertFalse(app.buttons["root.dischargedDownload"].exists)
    }

    /// ٣) نائب نشط: برضه مش على شاشة الفصل.
    func testAnActiveDeputyIsNotOnTheDischargeScreen() {
        let app = launch(role: "deputy", discharged: false)
        XCTAssertTrue(app.staticTexts["الرئيسية"].waitForExistence(timeout: 20),
                      "النائب النشط ما وصلش لشاشاته")
        XCTAssertFalse(app.buttons["root.dischargedDownload"].exists)
    }

    /// ٤) نائب مفصول: على شاشة الفصل، مش على شاشة المسؤول.
    func testADischargedDeputyIsOnTheDischargeScreen() {
        let app = launch(role: "deputy", discharged: true)
        XCTAssertTrue(app.buttons["root.dischargedDownload"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.staticTexts["الرئيسية"].exists)
    }

    /// ٥) زرار التنزيل في الديمو: بيقول إنه مش متاح، مش بيفضل يحمّل ومش بيدّعي نجاح.
    func testTheDownloadButtonIsHonestInTheDemoBuild() {
        let app = launch(role: "owner", discharged: true)
        let download = app.buttons["root.dischargedDownload"]
        XCTAssertTrue(download.waitForExistence(timeout: 20))
        download.tap()
        let honest = app.staticTexts["التصدير مش متاح في النسخة التجريبية."]
        XCTAssertTrue(honest.waitForExistence(timeout: 20),
                      "الزرار ما قالش إن التصدير مش متاح في الديمو")
    }

    /// ٦) زرار الانضمام بيفتح شاشة الكود.
    func testTheJoinButtonOpensTheJoinScreen() {
        let app = launch(role: "owner", discharged: true)
        let join = app.buttons["root.dischargedJoin"]
        XCTAssertTrue(join.waitForExistence(timeout: 20))
        join.tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 20),
                      "شاشة الكود ما فتحتش")
    }
}
