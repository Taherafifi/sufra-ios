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
        let door5_185 = openRequests(app)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 158, text: "شريط العنوان", ok: door5_185)
        XCTAssertTrue(door5_185, "شاشة طلبات السداد مافتحتش (PaymentRequestsView.swift:158)")
        let door5_180 = app.buttons["الإيصال"].waitForExistence(timeout: 20)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 73, text: "الإيصال", ok: door5_180)
        XCTAssertTrue(door5_180,
        "«الإيصال» مش في صف الطلب (PaymentRequestsView.swift:73)")
        let door5_181 = app.buttons["تأكيد"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 84, text: "تأكيد", ok: door5_181)
        XCTAssertTrue(door5_181,
        "«تأكيد» مش في صف الطلب (PaymentRequestsView.swift:84)")
        let door5_182 = app.buttons["رفض"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 94, text: "رفض", ok: door5_182)
        XCTAssertTrue(door5_182,
        "«رفض» مش في صف الطلب (PaymentRequestsView.swift:94)")
        let door5_958 = app.staticTexts["آخر القرارات"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 129, text: "آخر القرارات", ok: door5_958)
        XCTAssertTrue(door5_958,
        "قسم «آخر القرارات» مش على الشاشة (PaymentRequestsView.swift:129)")

        app.buttons["payreq.confirm"].firstMatch.tap()
        let door5_1134 = app.textFields["المبلغ"].waitForExistence(timeout: 15)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 167, text: "المبلغ", ok: door5_1134)
        XCTAssertTrue(door5_1134,
        "حقل «المبلغ» مش في تنبيه التأكيد (PaymentRequestsView.swift:167)")
        // «تأكيد» موجود كمان على زرار الصف، فالسؤال على التنبيه نفسه مش على app.buttons (مراجعة seq1099)
        let alertConfirm = app.alerts.buttons["تأكيد"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 168, text: "تأكيد", ok: alertConfirm)
        print("ITEMS44-DOOR5 PaymentRequestsView.swift:168 \(alertConfirm ? "PASS" : "FAIL") تأكيد")
        XCTAssertTrue(alertConfirm,
                      "«تأكيد» مش في تنبيه التأكيد (PaymentRequestsView.swift:168)")
        let door5_187 = app.buttons["إلغاء"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 172, text: "إلغاء", ok: door5_187)
        XCTAssertTrue(door5_187,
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
        let door5_1135 = app.textFields["السبب"].waitForExistence(timeout: 15)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 174, text: "السبب", ok: door5_1135)
        XCTAssertTrue(door5_1135,
        "حقل «السبب» مش في تنبيه الرفض (PaymentRequestsView.swift:174)")
        let door5_188 = app.buttons["رفض الطلب"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 175, text: "رفض الطلب", ok: door5_188)
        XCTAssertTrue(door5_188,
        "«رفض الطلب» مش في تنبيه الرفض (PaymentRequestsView.swift:175)")
        let door5_189 = app.buttons["إلغاء"].waitForExistence(timeout: 10)
        Door5ItemPrinter.line(file: "PaymentRequestsView.swift", line: 179, text: "إلغاء", ok: door5_189)
        XCTAssertTrue(door5_189,
        "«إلغاء» مش في تنبيه الرفض (PaymentRequestsView.swift:179)")
        app.buttons["إلغاء"].firstMatch.tap()
    }
}
