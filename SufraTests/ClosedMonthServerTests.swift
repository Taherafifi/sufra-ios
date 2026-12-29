import XCTest
@testable import Sufra

/// باب ٢ — البندان ١١ و٢٣: الرفض اللي جاي من السيرفر بيتقرا بالاسم، والجملة واحدة في الاتنين.
///
/// الحارس بقى على الطاولة كمان (`2026-12-29_closed_month_guard.sql`) وبيرمي
/// `closed_month_readonly`. لو العميل ما قراهوش بالاسم، الرفض كان هيوصل للمستخدم كإنجليزي تقني مع
/// «خد صورة وابعتها» — يعني حارس موجود ورسالة مالهاش معنى.
final class ClosedMonthServerTests: XCTestCase {

    func testTheServersClosedMonthRefusalHasTheAppsOwnSentence() {
        let sentence = SaveRefusal.message(code: "closed_month_readonly",
                                           reason: "closed_month_readonly", fallback: "x")
        XCTAssertEqual(sentence, MonthCloseGate.readOnlyNote)
    }

    func testTheRefusalIsReadEvenWhenOnlyTheReasonArrives() {
        let sentence = SaveRefusal.message(code: nil, reason: "closed_month_readonly", fallback: "x")
        XCTAssertEqual(sentence, MonthCloseGate.readOnlyNote)
    }

    func testAVersionConflictStillSaysLoadTheNewOne() {
        let sentence = SaveRefusal.message(code: "PT409", reason: "version_conflict", fallback: "x")
        XCTAssertTrue(sentence.contains("حمّل الجديد"))
    }

    func testAnUnknownRefusalStillSaysSomething() {
        XCTAssertEqual(SaveRefusal.message(code: "zzz", reason: "zzz", fallback: "جملة السيرفر"),
                       "جملة السيرفر")
    }
}
