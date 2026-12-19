import XCTest
@testable import Sufra

/// تغيير إيميل الدخول: الجلسة بعده، وإيه اللي بيتقال له.
final class EmailChangeTests: XCTestCase {

    /// بند ٧٣: الجلسة اللي ماتت مع تغيير الإيميل ما تتكتبش في الكيتشين.
    /// السيناريو: كلمة السر صح، والسيرفر غيّر الإيميل فعلاً، وبعدها نداء `GET /auth/v1/user`
    /// بالتوكن القديم اترفض، يعني الجلسة انتهت. قبل الإصلاح الكود كان بيحط الإيميل الجديد على
    /// الجلسة القديمة ويحفظها في الكيتشين، فالتطبيق بيفتح على جلسة ميتة بتفشل في كل نداء.
    /// المطلوب: الجلسة تتمسح، والرسالة تقول يسجّل الدخول تاني.
    func testADeadSessionIsClearedNotKept() {
        XCTAssertEqual(EmailChange.sessionAfter(alive: false), .clear,
                       "a session the change killed is never written back")
        XCTAssertEqual(EmailChange.sessionAfter(alive: true), .keep,
                       "a session that survived keeps the new address")
    }

    /// بند ٢٣٣: النجاح بيتعرف من النتيجة، مش من أول كلمة في رسالة عربية.
    /// السيناريو: السيرفر غيّر الإيميل، والشاشة بتقرا النص الراجع وتشوف بيبدأ بـ«تم.» ولا لأ. أي
    /// تعديل في صياغة الرسالة، أو رسالة سيرفر جاية بالعربي، كان بيقلب نجاح لفشل أو العكس، من غير
    /// ما حد يلمس المنطق. المطلوب: أربع نهايات معروفة، والنجاح علم على النهاية نفسها.
    func testTheEndingDecidesSuccessNotTheWording() {
        XCTAssertEqual(EmailChange.outcome(changed: true, pending: false, alive: true, wanted: "a@b.c"),
                       .changed("a@b.c"))
        XCTAssertEqual(EmailChange.outcome(changed: true, pending: false, alive: false, wanted: "a@b.c"),
                       .changedSessionEnded("a@b.c"))
        XCTAssertEqual(EmailChange.outcome(changed: false, pending: true, alive: true, wanted: "a@b.c"),
                       .pending("a@b.c"), "an unconfirmed address has not changed yet")
        XCTAssertEqual(EmailChange.outcome(changed: false, pending: false, alive: true, wanted: "a@b.c"),
                       .refused(EmailChange.notChanged))

        XCTAssertTrue(EmailChange.Outcome.changed("a@b.c").isSuccess)
        XCTAssertTrue(EmailChange.Outcome.changedSessionEnded("a@b.c").isSuccess,
                      "the address did change, he only has to sign in again")
        XCTAssertFalse(EmailChange.Outcome.pending("a@b.c").isSuccess)
        XCTAssertFalse(EmailChange.Outcome.refused("x").isSuccess)
        XCTAssertTrue(EmailChange.Outcome.changed("a@b.c").message.hasPrefix("تم."),
                      "the sentence is written, not parsed")
    }
}
