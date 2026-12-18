import XCTest
@testable import Sufra

/// ١٥٨ — إشعار حالة طلب السداد بيطلع مرة واحدة، ومش بيطلع لو أول فتح كان بعد التأكيد.
///
/// السيناريو (اتكتب قبل الكود):
/// - طلب لسه مستني، وبعده بقى «مؤكد» → إشعار واحد.
/// - أول مرة يشوف الطلب وهي «مرفوض» (يعني ما شافوش مستني) → إشعار برضه، مش سكوت.
/// - الإشعار اللي ما اتقفلش بيفضل موجود في الفتحة اللي بعدها، ومايتكررش مرتين.
final class PayStatusSeenTests: XCTestCase {

    private func request(_ id: Int, _ status: String, amount: Double = 100) throws -> PaymentRequest {
        let json = """
        {"id":\(id),"user_id":"u1","officer_ref":"o1","officer_name":"محمود","amount":\(amount),
         "note":"","status":"\(status)","created_at":"2026-12-10T10:00:00Z",
         "confirmed_amount":\(amount),"decision_note":""}
        """
        return try JSONDecoder().decode(PaymentRequest.self, from: Data(json.utf8))
    }

    func testAPendingRequestThatGetsConfirmedSpeaksOnce() throws {
        let pending = try request(1, "pending")
        let first = PayStatusSeen.update(requests: [pending], stored: [:], carried: [])
        XCTAssertEqual(first.notices, [])
        XCTAssertEqual(first.seen["1"], "pending")

        let confirmed = try request(1, "confirmed")
        let second = PayStatusSeen.update(requests: [confirmed], stored: first.seen, carried: first.notices)
        XCTAssertEqual(second.notices.count, 1)

        let third = PayStatusSeen.update(requests: [confirmed], stored: second.seen, carried: second.notices)
        XCTAssertEqual(third.notices.count, 1, "مايتكررش في كل فتحة")
    }

    func testADecisionSeenForTheFirstTimeIsStillNews() throws {
        let rejected = try request(2, "rejected", amount: 250)
        let update = PayStatusSeen.update(requests: [rejected], stored: [:], carried: [])
        XCTAssertEqual(update.notices.count, 1, "أول فتح بعد القرار لازم يقول، مش يسكت")
        XCTAssertTrue(update.notices[0].contains("250"), update.notices[0])
    }

    func testANoticeThatWasNotDismissedComesBack() throws {
        let confirmed = try request(3, "confirmed", amount: 400)
        let carried = ["✓ اتأكد طلب سدادك: 400 جنيه"]
        let update = PayStatusSeen.update(requests: [confirmed], stored: ["3": "confirmed"], carried: carried)
        XCTAssertEqual(update.notices, carried, "الإشعار اللي ما اتقفلش مايضيعش")
    }
}
