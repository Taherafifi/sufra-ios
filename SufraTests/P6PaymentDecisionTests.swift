import XCTest
@testable import Sufra

/// ٢٦١ — «رفض الطلب» مابيرفضش خالص.
///
/// السيناريو (اتكتب قبل الكود): ارفض طلب سداد في الديمو → الطلب يتعلّم مرفوض والحالة تتغير على
/// الشاشة. العيب: الـalert بيصفّر الطلب أول ما الزرار بيتداس، فـ`reject()` كانت بتقرا nil وترجع
/// من غير ما تنادي السيرفر. نفس الترتيب كان في «تأكيد».
final class P6PaymentDecisionTests: XCTestCase {

    private struct Request: Equatable {
        let id: String
        let amount: Double
    }

    func testRejectActsOnTheRequestTheAlertWasOpenedWith() {
        var rejecting = PendingDecision<Request>()
        let request = Request(id: "r1", amount: 250)
        rejecting.ask(request)
        XCTAssertEqual(rejecting.take(), request)
    }

    func testARejectedRequestCannotBeActedOnTwice() {
        var rejecting = PendingDecision<Request>()
        rejecting.ask(Request(id: "r1", amount: 250))
        _ = rejecting.take()
        XCTAssertNil(rejecting.take(), "قرار واحد بس للطلب، والدوسة التانية مالهاش طلب")
    }

    func testConfirmAndRejectAreTwoSeparateDecisions() {
        var confirming = PendingDecision<Request>()
        var rejecting = PendingDecision<Request>()
        let request = Request(id: "r1", amount: 250)
        confirming.ask(request)
        rejecting.cancel()
        XCTAssertEqual(confirming.take(), request, "إلغاء الرفض مايلغيش التأكيد")
        XCTAssertFalse(rejecting.isAsking)
    }
}
