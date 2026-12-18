import XCTest
@testable import Sufra

/// ١٦٦ — زرار بيسيب الشاشة ساكتة.
///
/// السيناريو (اتكتب قبل الكود): خمسة أزرار كانت بترجع في صمت لما شرطها ما يتحققش (سجّل العجز في
/// التقفيل، سدّد في حساب الأشخاص، إضافة في بداية الحساب، سجّل في الجدول، إضافة بضاعة في رصيد
/// البداية): مفيش كتابة ومفيش كلمة، فالزرار بيبان عطلان. القاعدة واحدة للخمسة: الزرار مقفول
/// والرسالة تحته بتقول ناقص إيه — والنثريات هي الشاشة اللي كانت بتعمل كده صح.
final class P6ActionReplyTests: XCTestCase {

    func testAMissingNameIsSaid() {
        XCTAssertEqual(ActionReply.blocked([("", "اكتب الاسم.")]), "اكتب الاسم.")
        XCTAssertEqual(ActionReply.blocked([("   ", "اكتب الاسم.")]), "اكتب الاسم.",
                       "مسافات مش اسم")
    }

    func testTheFirstThingMissingIsTheLine() {
        let reply = ActionReply.blocked([("تمثال", "اكتب الاسم."), ("", "اكتب الكمية.")])
        XCTAssertEqual(reply, "اكتب الكمية.", "الترتيب زي ما النموذج بيتقري")
    }

    func testNothingMissingMeansTheButtonWorks() {
        XCTAssertNil(ActionReply.blocked([("تمثال", "اكتب الاسم.")]))
    }

    func testAnAmountHasToBeAboveZero() {
        XCTAssertEqual(ActionReply.blocked(amount: 0, reason: "اكتب المبلغ الأول."),
                       "اكتب المبلغ الأول.")
        XCTAssertNil(ActionReply.blocked(amount: 250, reason: "اكتب المبلغ الأول."))
    }

    func testAShortageBelowTheSlackIsNotRecorded() {
        // نصف جنيه هو السلاك اللي التقفيل بيقبله، وتحته مفيش حاجة تتسجل
        XCTAssertNotNil(ActionReply.blocked(amount: 0.2, below: 0.5, reason: "مفيش فرق يتسجل."))
        XCTAssertNil(ActionReply.blocked(amount: 0.8, below: 0.5, reason: "مفيش فرق يتسجل."))
        XCTAssertNil(ActionReply.blocked(amount: -3, below: 0.5, reason: "مفيش فرق يتسجل."),
                     "العجز بالسالب فرق برضه")
    }
}
