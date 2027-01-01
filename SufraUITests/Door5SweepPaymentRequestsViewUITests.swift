import XCTest

/// باب ٥ — مسح شاشة «طلبات السداد» (PaymentRequestsView.swift).
/// كل بند بيطبع سطره هو: DOOR5-ITEM PaymentRequestsView.swift:<سطر> PASS|FAIL.
final class Door5SweepPaymentRequestsViewUITests: XCTestCase {

    func testThePaymentRequestsViewScreenRecordsItsNamedItems() {
        let app = door5DemoOwner()
        guard door5OpenMore(app, "طلبات السداد", id: "more.payrequests") else {
            return XCTFail("«طلبات السداد» مش في المزيد")
        }
        _ = app.navigationBars["طلبات السداد"].waitForExistence(timeout: 40)
        door5Skip(file: "PaymentRequestsView.swift", line: 48, "قسم «آخر قرار» بيظهر بعد ما يتاخد قرار على طلب — مفيش قرار في الديمو")
        door5Record(app, .text, "طلبات السداد", file: "PaymentRequestsView.swift", line: 120)
        door5Skip(file: "PaymentRequestsView.swift", line: 121, "نص بديل بيظهر لما مفيش طلبات مستنية قرار — الديمو فيه طلبات")
        door5Record(app, .text, "القرار هنا هو اللي بيسجّل السداد في حسابات الميس. الطلب لوحده مش بيحرّك أي رقم، والطلب اللي اتقرر ما بيتقررش تاني.", file: "PaymentRequestsView.swift", line: 150)
        door5Shot(app, "طلبات السداد")
        door5Finish("طلبات السداد")
    }
}
