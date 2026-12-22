import XCTest
@testable import Sufra

/// السداد المؤكد بعد أحدث ٤٠ طلب (F-PAY-01/02/03 · BRK-PAY).
///
/// الحكم هنا على الجمل والقاعدة، مش على الشبكة: السيرفر بيأكد، والمستند له رأي تاني، والكشف
/// بيشوف آخر ٤٠ طلب بس — التلاتة لازم يتقالوا بالاسم.
final class PaymentWindowTests: XCTestCase {

    /// الحد نفسه: لما الكشف يتملي، النافذة بتتسمّى؛ وقبل ما يتملي مفيش كلام.
    func testTheWindowIsNamedOnlyWhenThePageIsFull() {
        XCTAssertNotNil(PaymentsEngine.windowNote(pageSize: 40, limit: 40))
        XCTAssertNotNil(PaymentsEngine.windowNote(pageSize: 40, limit: 40))
        XCTAssertNil(PaymentsEngine.windowNote(pageSize: 39, limit: 40))
        XCTAssertNil(PaymentsEngine.windowNote(pageSize: 0, limit: 40))
    }

    /// الجملة بتقول الرقم بالحرف، وتقول اللي يعمله — مش مجرد «فيه حاجة ناقصة».
    func testTheWindowSentenceNamesTheNumberAndTheWayOut() throws {
        let line = try XCTUnwrap(PaymentsEngine.windowNote(pageSize: 40, limit: 40))
        XCTAssertTrue(line.contains("40"), "الجملة لازم تسمّي الحد: \(line)")
        XCTAssertTrue(line.contains("المراجعة"), "الجملة لازم تقول إن المراجعة مش شايفاه: \(line)")
    }

    /// السيرفر قال آه والمستند ماسجّلش: الجملة بتسمّي الاسم والمبلغ والسبب، ومابتقولش «اتسجّل».
    func testTheConfirmedOnlySentenceIsHonest() {
        let line = PaymentsEngine.confirmedOnlySentence(name: "سيد", amount: 150,
                                                        why: "الشبكة قطعت")
        XCTAssertTrue(line.hasPrefix("القرار اتسجل على السيرفر"), line)
        XCTAssertTrue(line.contains("150"), line)
        XCTAssertTrue(line.contains("سيد"), line)
        XCTAssertTrue(line.contains("الشبكة قطعت"), line)
        XCTAssertFalse(line.hasPrefix("اتسجّل"), "مش مسموح نقول اتسجّل والدفتر مالوش سطر")
    }

    /// ولو مفيش سبب مقروء، الجملة بتفضل كاملة من غير قوسين فاضيين.
    func testTheConfirmedOnlySentenceWithoutAReason() {
        let line = PaymentsEngine.confirmedOnlySentence(name: "", amount: 75, why: "")
        XCTAssertFalse(line.contains("()"), line)
        XCTAssertFalse(line.contains("لـ "), "اسم فاضي مايخليش «لـ» معلقة: \(line)")
    }

    /// النتيجة نفسها: «اتسجل» و«اتأكد بس» مش نفس الحالة.
    func testTheOutcomeKeepsTheTwoCasesApart() {
        XCTAssertEqual(PaymentsEngine.DecisionOutcome.recorded, .recorded)
        XCTAssertNotEqual(PaymentsEngine.DecisionOutcome.recorded, .confirmedOnly("س"))
        XCTAssertNotEqual(PaymentsEngine.DecisionOutcome.recorded, .refused)
    }

    /// سطر النافذة بيتكتب مرة واحدة: الماركر هو اللي بيمنع التكرار في كل زيارة للشاشة.
    func testTheWindowLineIsWrittenOnce() {
        let marker = "كشف طلبات السداد بيشوف آخر"
        let empty: [String: Any] = ["log": [[String: Any]]()]
        XCTAssertFalse(PaymentsEngine.alreadyLogged(empty, marker: marker))
        let written: [String: Any] = ["log": [["a": marker + " 40 طلب بس"]]]
        XCTAssertTrue(PaymentsEngine.alreadyLogged(written, marker: marker))
    }
}
