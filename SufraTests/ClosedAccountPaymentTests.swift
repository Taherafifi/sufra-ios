import XCTest
@testable import Sufra

/// بند ٣٢ب: طلب سداد لحساب اتقفل بتصفية مدفوعة.
///
/// التصفية صفّرت حسابه وحرّكت الفلوس. الموافقة على طلب بعده بتطلّع كاش من الدرج وتنزّل على حساب
/// محدش بيقراه — الخزنة بتتحرك وحسابه بيفضل صفر.
final class ClosedAccountPaymentTests: XCTestCase {

    private func request(_ json: String) throws -> PaymentRequest {
        try JSONDecoder().decode(PaymentRequest.self, from: Data(json.utf8))
    }

    private let pending = """
    {"id":7,"user_id":"u1","officer_ref":"o1","officer_name":"محمود",
     "amount":100,"status":"pending"}
    """

    func testAPaymentForAClosedAccountIsRefusedAndAnOpenOneIsNot() throws {
        let r = try request(pending)
        XCTAssertTrue(r.isPending)

        let closed = PaymentsEngine.decisionProblem(r, officerExists: true, isManager: true,
                                                    approving: true, amount: 100, closed: true)
        XCTAssertEqual(closed, PaymentsEngine.closedAccount, "a closed account refuses the approval")

        let open = PaymentsEngine.decisionProblem(r, officerExists: true, isManager: true,
                                                  approving: true, amount: 100, closed: false)
        XCTAssertNil(open, "and the same request on an open account goes through")

        let refusing = PaymentsEngine.decisionProblem(r, officerExists: true, isManager: true,
                                                      approving: false, amount: 0, closed: true)
        XCTAssertNil(refusing, "refusing a request moves no money, so a closed account can still be refused")
    }

    /// الحساب بيتقفل بالتصفية المدفوعة نفسها: الحالة بتتقري من المستند مش من شاشة.
    func testAClosedAccountIsOneWhoseSettleWasPaid() throws {
        let fixture = """
        {"per":3,"cash0":5000,"officers":[{"id":"o1","name":"محمود","dep":750,"req":750}],
         "settle":[{"id":"s1","o":"o1","n":"محمود","net":350,"paid":true,"d":"2026-12-31"}]}
        """
        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(fixture.utf8)) as? [String: Any])
        let d = try JSONDecoder().decode(BattalionData.self,
                                         from: JSONSerialization.data(withJSONObject: raw))
        XCTAssertTrue(SettleEngine.closedByPaidSettle(d, officerID: "o1"))
        XCTAssertFalse(SettleEngine.closedByPaidSettle(d, officerID: "o2"))
    }
}
