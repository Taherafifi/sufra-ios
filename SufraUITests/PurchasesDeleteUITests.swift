import XCTest

/// حذف مشتريات من السجل: الشاشة كانت بتوعد بالسحب (ومفيش swipe action) والضغط الطويل كان
/// بيسيب السبب في كارت فوق أول الصفحة، فالرفض كان بيبان كأن الحذف «ما اتنفذش».
/// الاختبار بيدوس زر الحذف الظاهر ويراجع إن السبب بيظهر على نفس الشاشة.
///
/// ملاحظة مقصودة: كل صفوف الديمو مرفوضة بالحارس (أرز عليه سداد مورد ٢٠٠، والباقي مدفوع)،
/// فمفيش صف بيتحذف فعلًا في الديمو — ومسار السلة والاسترجاع محتاج صف قابل للحذف.
final class PurchasesDeleteUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testARefusedDeleteSaysWhyOnTheSameScreen() throws {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        XCTAssertTrue(app.staticTexts["home.cash"].waitForExistence(timeout: 120),
                      "الرئيسية did not render in demo mode")

        guard app.tapTab("المشتريات") else {
            XCTFail("تاب المشتريات مش ظاهر"); return
        }
        // «أرز»: الصف الوحيد اللي عليه فلوس لسه (٨٠٠ من ٨٠٠ واتدفع ٦٠٠) وعليه سداد مورد ٢٠٠،
        // فالحارس بيرفضه بسبب مكتوب — وده اللي لازم يبان على الشاشة
        let item = app.staticTexts["أرز"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 40), "مفيش صف مشتريات")

        let trash = app.buttons["buy.row.delete"].firstMatch
        guard trash.waitForExistence(timeout: 30) else {
            XCTFail("زر الحذف الظاهر مش على الكارت"); return
        }
        XCTAssertTrue(trash.isHittable, "زر الحذف مش بيتلمس")
        trash.tap()

        let confirm = app.buttons["احذف"].firstMatch
        guard confirm.waitForExistence(timeout: 20) else {
            XCTFail("تأكيد الحذف ماطلعش"); return
        }
        confirm.tap()

        // السبب لازم يبان في تنبيه على نفس الشاشة، مش في كارت فوق
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 20),
                      "الحذف اترفض من غير ما يقول السبب على الشاشة")
        let said = alert.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        XCTAssertTrue(said.contains("اتدفع") || said.contains("فترة مقفولة") || said.contains("اتاكلت"),
                      "التنبيه مافيهوش سبب مفهوم: «\(said)»")
        alert.buttons["تمام"].firstMatch.tap()

        XCTAssertTrue(item.exists, "الصف اتشال رغم إن الحارس رفض — الحارس مش شغال")
    }
}
