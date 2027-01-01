import XCTest

/// باب ٥ — شاشة المفصول (`RootGate.Screen.discharged`).
///
/// الشاشة دي بتفتح لحساب `status = discharged`، وده مش بيحصل في الديمو العادي.
/// `AppModel.enterDemo` بياخد `SUFRA_DEMO_DISCHARGED=1` وبيحط `status` مختلف على العضو،
/// فالبوابة (`RootGate.screen`) بترجع `.discharged` قبل ما تقرا الدور أصلاً.
///
/// البنود اللي بيتثبتها:
/// `RootView.swift:355` «خروج من الحساب» على شاشة الفصل
/// `RootView.swift:366` «إلغاء» فوق شيت الانضمام
///
/// **مش مكتوبين هنا** (الشاشة التانية، مش الحالة دي):
/// `:312` «خروج من الحساب» جوّه `checkingScreen` — بتظهر بس لما `memberState == .loading` يعدّي
/// المهلة، و`enterDemo` بيحط `.loaded` فورًا فالحالة دي مش بتتحقق في الديمو.
/// `:465` «خروج من الحساب» جوّه `memberUnknown` — بتظهر بس لما `memberState == .failed`،
/// ومفيش متغيّر ديمو بيعمل كده.
/// `:391` «إلغاء» جوّه `battalionPicker` — البيكر بيفتح لما `MemberExport.choice` ترجّع أكتر من
/// كتيبة، و`AppModelExport.exportBattalions` في الديمو بترجّع مشكلة («التصدير مش متاح في النسخة
/// التجريبية») وقائمة فاضية، فالبيكر مش بيتفتح.
final class Door5DischargedStateUITests: XCTestCase {

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launchEnvironment["SUFRA_DEMO_DISCHARGED"] = "1"
        app.launch()
        return app
    }

    /// شاشة الفصل: زرار الخروج عليها، وشيت الانضمام بيتقفل بـ«إلغاء» من غير ما ينضم لحاجة.
    func testTheDischargedScreenRecordsItsSignOutAndTheJoinSheetCancel() {
        let app = launch()
        XCTAssertTrue(app.buttons["root.dischargedSignOut"].waitForExistence(timeout: 120),
                      "شاشة المفصول مافتحتش — `SUFRA_DEMO_DISCHARGED` مش واصل")
        XCTAssertFalse(app.staticTexts["الرئيسية"].exists, "المفصول شاف تاب الرئيسية — دي شاشة كتيبة")

        door5Record(app, .button, "خروج من الحساب", file: "RootView.swift", line: 355)

        let join = app.buttons["root.dischargedJoin"]
        XCTAssertTrue(join.exists, "زرار «انضم بكود» مش على شاشة الفصل")
        join.tap()
        XCTAssertTrue(app.buttons["root.joinCancel"].waitForExistence(timeout: 20),
                      "شيت الانضمام مافتحش")
        door5Record(app, .button, "إلغاء", file: "RootView.swift", line: 366)

        app.buttons["root.joinCancel"].tap()
        XCTAssertTrue(app.buttons["root.dischargedSignOut"].waitForExistence(timeout: 20),
                      "الشيت ما اتقفلش، أو الشاشة اتغيّرت بعد «إلغاء»")
        door5Finish("شاشة المفصول")
    }
}
