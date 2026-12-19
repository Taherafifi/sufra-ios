import XCTest
@testable import Sufra

/// ١٤٨ — بانر الملاحظة بيضيع في بوابة التحميل والفشل.
///
/// السيناريو (اتكتب قبل الكود): في فورم الشراء، ارفع صورة الفاتورة والنت مقطوع. البوابة تقفل،
/// والرسالة اللي بتقول «اتحفظت على الموبايل بس» لازم تفضل على الشاشة. اللي كان بيحصل: الرسالة
/// كانت بتتكتب في `model.error`، و`.onAppear` بتاع الفورم بيفضّيه، فبتختفي قبل ما تتقري.
final class P6UploadNoteTests: XCTestCase {

    func testAPhotoThatStayedOnThePhoneSaysSo() {
        let note = UploadNote.after(uploaded: false, keptOnPhone: true)
        XCTAssertEqual(note, UploadNote.phoneOnly)
        XCTAssertFalse(note.isEmpty, "الرسالة مش بتضيع لما البوابة تقفل")
    }

    func testAPhotoThatDidNotEvenStaySaysThat() {
        XCTAssertEqual(UploadNote.after(uploaded: false, keptOnPhone: false), UploadNote.failed)
    }

    func testWhatTheServerSaidBeatsTheGenericLine() {
        let note = UploadNote.after(uploaded: false, keptOnPhone: true, serverSaid: "مقدرتش أرفع الصورة (413).")
        XCTAssertEqual(note, "مقدرتش أرفع الصورة (413).")
    }

    func testASuccessfulUploadHasNothingToSay() {
        XCTAssertTrue(UploadNote.after(uploaded: true, keptOnPhone: false).isEmpty,
                      "صورة وصلت مابتسيبش بانر")
        XCTAssertTrue(UploadNote.after(uploaded: true, keptOnPhone: true).isEmpty)
    }
}
