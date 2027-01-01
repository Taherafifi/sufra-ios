import XCTest

/// باب ٥: شاشة طلبات السداد — العنوان، صف الطلب المعلّق وأزراره، وتنبيهَي التأكيد والرفض.
/// الفيكستشر فيه طلب معلّق واحد (9001) وطلب متقرر (9002)، والتستات بتقفل التنبيهات بـ«إلغاء» — مفيش قرار بيتسجل.
final class Door5PaymentRequestsUITests: XCTestCase {

    private func demoOwner() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["SUFRA_RESET_SESSION"] = "1"
        app.launchEnvironment["SUFRA_RESET_LOCKOUT"] = "1"
        app.launchEnvironment["SUFRA_DEMO"] = "1"
        app.launchEnvironment["SUFRA_DEMO_ROLE"] = "owner"
        app.launch()
        return app
    }

    private func openRequests(_ app: XCUIApplication) -> Bool {
        guard app.staticTexts["home.cash"].waitForExistence(timeout: 120) else { return false }
        guard app.tapTab("المزيد") else { return false }
        guard app.navigationBars["المزيد"].waitForExistence(timeout: 30) else { return false }
        do { try app.openMoreRow("more.payrequests", title: "طلبات السداد") } catch { return false }
        return app.navigationBars["طلبات السداد"].waitForExistence(timeout: 20)
    }

    /// PaymentRequestsView.swift:158 شريط العنوان · :129 «آخر القرارات» · :73 «الإيصال» · :84 «تأكيد» · :94 «رفض»
    /// وكمان تنبيه التأكيد: :167 «المبلغ» · :168 «تأكيد» · :172 «إلغاء».
    func testTheRequestsScreenAndConfirmAlert() {
        let app = demoOwner()
        XCTAssertTrue(openRequests(app), "شاشة طلبات السداد مافتحتش (PaymentRequestsView.swift:158)")
        XCTAssertTrue(app.buttons["الإيصال"].waitForExistence(timeout: 20),
                      "«الإيصال» مش في صف الطلب (PaymentRequestsView.swift:73)")
        XCTAssertTrue(app.buttons["تأكيد"].waitForExistence(timeout: 10),
                      "«تأكيد» مش في صف الطلب (PaymentRequestsView.swift:84)")
        XCTAssertTrue(app.buttons["رفض"].waitForExistence(timeout: 10),
                      "«رفض» مش في صف الطلب (PaymentRequestsView.swift:94)")
        XCTAssertTrue(app.staticTexts["آخر القرارات"].waitForExistence(timeout: 10),
                      "قسم «آخر القرارات» مش على الشاشة (PaymentRequestsView.swift:129)")

        app.buttons["payreq.confirm"].firstMatch.tap()
        XCTAssertTrue(app.textFields["المبلغ"].waitForExistence(timeout: 15),
                      "حقل «المبلغ» مش في تنبيه التأكيد (PaymentRequestsView.swift:167)")
        // «تأكيد» موجود كمان على زرار الصف، فالسؤال على التنبيه نفسه مش على app.buttons (مراجعة seq1099)
        let alertConfirm = app.alerts.buttons["تأكيد"].waitForExistence(timeout: 10)
        print("ITEMS44-DOOR5 PaymentRequestsView.swift:168 \(alertConfirm ? "PASS" : "FAIL") تأكيد")
        XCTAssertTrue(alertConfirm,
                      "«تأكيد» مش في تنبيه التأكيد (PaymentRequestsView.swift:168)")
        XCTAssertTrue(app.buttons["إلغاء"].waitForExistence(timeout: 10),
                      "«إلغاء» مش في تنبيه التأكيد (PaymentRequestsView.swift:172)")
        app.buttons["إلغاء"].firstMatch.tap()
    }

    /// تنبيه الرفض: PaymentRequestsView.swift:174 «السبب» · :175 «رفض الطلب» · :179 «إلغاء».
    func testTheRejectAlertShowsItsFieldAndButtons() {
        let app = demoOwner()
        XCTAssertTrue(openRequests(app), "شاشة طلبات السداد مافتحتش")
        let reject = app.buttons["payreq.reject"].firstMatch
        XCTAssertTrue(reject.waitForExistence(timeout: 20), "زرار «رفض» مش في صف الطلب")
        reject.tap()
        XCTAssertTrue(app.textFields["السبب"].waitForExistence(timeout: 15),
                      "حقل «السبب» مش في تنبيه الرفض (PaymentRequestsView.swift:174)")
        XCTAssertTrue(app.buttons["رفض الطلب"].waitForExistence(timeout: 10),
                      "«رفض الطلب» مش في تنبيه الرفض (PaymentRequestsView.swift:175)")
        XCTAssertTrue(app.buttons["إلغاء"].waitForExistence(timeout: 10),
                      "«إلغاء» مش في تنبيه الرفض (PaymentRequestsView.swift:179)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
