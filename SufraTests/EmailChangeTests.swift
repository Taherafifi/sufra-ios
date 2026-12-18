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
}
