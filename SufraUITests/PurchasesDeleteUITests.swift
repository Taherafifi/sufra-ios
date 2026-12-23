import XCTest

/// حذف مشتريات من شاشة التفاصيل: الشاشة كانت بتقول «الحذف بالسحب على السطر» والسطر مالهاش
/// swipe action، فالحذف ما كانش بيتنفذ. الاختبار بيدوس الزر اللي بقى موجود ويراجع إن الصف اتشال.
final class PurchasesDeleteUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testAPurchaseIsDeletedFromItsDetailScreen() throws {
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
        let item = app.staticTexts["صابون"].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 40), "مفيش صف مشتريات يفتح")
        item.tap()

        let delete = app.buttons["buy.detail.delete"]
        guard delete.waitForExistence(timeout: 30) else {
            XCTFail("زر الحذف مش في شاشة التفاصيل"); return
        }
        XCTAssertTrue(delete.isHittable, "زر الحذف مش بيتلمس")
        delete.tap()

        let confirm = app.buttons["احذف"].firstMatch
        guard confirm.waitForExistence(timeout: 20) else {
            XCTFail("تأكيد الحذف ماطلعش"); return
        }
        confirm.tap()

        XCTAssertTrue(app.staticTexts["buy.search"].waitForExistence(timeout: 30),
                      "الشاشة مارجعتش للسجل بعد الحذف")
        XCTAssertTrue(item.waitForNonExistence(timeout: 20),
                      "الصف لسه في السجل بعد تأكيد الحذف — الحذف ما اتنفذش")
    }
}
