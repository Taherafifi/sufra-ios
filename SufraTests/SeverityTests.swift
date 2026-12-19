import XCTest
@testable import Sufra

/// ١٢٩ — درجة الخطورة بتتقرا من نص عربي.
///
/// السيناريو (اتكتب قبل الكود): الشهور المؤرشفة بتيجي من الويب ودرجة الخطورة فيها كنص، والمقارنات
/// هنا بـ"bad" الإنجليزي. أي كلمة عربية كانت بتقع في «ملاحظة»، فشهر فيه أخطاء بيتقرا كله ملاحظات.
/// المطلوب: القراءة بتوحّد الكلمتين اللي الشاشات نفسها بتستخدمهم («خطأ» و«ملاحظة»).
final class SeverityTests: XCTestCase {

    func testTheArabicWordForAnErrorReadsAsAnError() {
        XCTAssertEqual(Severity.normalized("خطأ"), "bad")
        XCTAssertTrue(Severity.isBad("خطأ"))
        XCTAssertTrue(Severity.isBad("bad"))
    }

    func testANoteStaysANote() {
        XCTAssertEqual(Severity.normalized("ملاحظة"), "warn")
        XCTAssertFalse(Severity.isBad("ملاحظة"))
        XCTAssertFalse(Severity.isBad("warn"))
    }

    func testAnEmptyOrUnknownValueFallsBackToANote() {
        XCTAssertEqual(Severity.normalized(""), "warn")
        XCTAssertEqual(Severity.normalized("  "), "warn")
        XCTAssertEqual(Severity.normalized("حاجة تانية"), "warn")
    }
}
