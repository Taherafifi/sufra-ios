import XCTest
@testable import Sufra

/// ٢٦٠ — «فصل» العضو مابيفصلش خالص. و١٨٦ — «فصل» مبيعملش حاجة لو القايمة اتغيّرت بين الرسمة والدوسة.
///
/// السيناريو (اتكتب قبل الكود): دوس «فصل» على عضو في الديمو، أقبل التنبيه → العضو يتشال من قايمة
/// المسؤولين ويظهر في السجل. العيب: الـalert بيصفّر حالته أول ما الزرار بيتداس، فالدالة اللي بتقرا
/// الصف بتلاقيه nil ومابيحصلش أي حاجة. وكمان الصف كان بيتجاب من `members` وقت الدوسة، فقايمة
/// اتحدّثت بين الرسمة والدوسة كانت بتبلّع الدوسة برضه.
final class P6MembersDischargeTests: XCTestCase {

    private struct Row: Equatable {
        let id: String
        let name: String
    }

    func testTheButtonActsOnTheRowTheAlertWasOpenedWith() {
        var pending = PendingDecision<Row>()
        let row = Row(id: "u1", name: "أحمد")
        pending.ask(row)
        XCTAssertTrue(pending.isAsking)
        XCTAssertEqual(pending.take(), row, "الدوسة لازم تنفّذ على الصف اللي فتح التنبيه")
    }

    func testTakingTheRowClearsTheAlert() {
        var pending = PendingDecision<Row>()
        pending.ask(Row(id: "u1", name: "أحمد"))
        _ = pending.take()
        XCTAssertFalse(pending.isAsking)
        XCTAssertNil(pending.take(), "دوسة تانية على تنبيه اتقفل مالهاش صف تعمل عليه")
    }

    func testDismissingTheAlertLosesTheRow() {
        var pending = PendingDecision<Row>()
        pending.ask(Row(id: "u1", name: "أحمد"))
        pending.cancel()
        XCTAssertNil(pending.take(), "تنبيه اتقفل بالإلغاء ماينفّذش حاجة")
    }

    func testAskingAgainReplacesTheRow() {
        var pending = PendingDecision<Row>()
        pending.ask(Row(id: "u1", name: "أحمد"))
        pending.ask(Row(id: "u2", name: "محمود"))
        XCTAssertEqual(pending.take()?.id, "u2", "الصف الأخير اللي اتداس عليه هو اللي يتنفّذ")
    }
}
