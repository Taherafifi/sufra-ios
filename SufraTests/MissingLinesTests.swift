import XCTest
@testable import Sufra

/// ١٤٥ و٢٢٥ — السطور اللي بتتكلم لما حاجة مش موجودة.
///
/// السيناريو (اتكتب قبل الكود): قسم المسؤولين كان بيختفي لما مفيش نواب (فزرار الدعوة يختفي معاه)،
/// وصورة الفاتورة المتمسوحة كانت بتختفي من غير سطر. المطلوب: الاتنين يقولوا الحقيقة بكلام.
final class MissingLinesTests: XCTestCase {

    func testTheEmptyAdminsSectionSaysItIsEmpty() {
        XCTAssertFalse(InvitesEngine.noAdminsNote.isEmpty)
        XCTAssertTrue(InvitesEngine.noAdminsNote.contains("نواب"), InvitesEngine.noAdminsNote)
    }

    func testTheMissingPhotoLineSaysThePhotoIsGoneAndWhen() {
        let note = ReceiptStorage.missingPhotoNote
        XCTAssertTrue(note.contains("الصورة"), note)
        XCTAssertTrue(note.contains("\(ReceiptStorage.retentionDays)"), note)
    }
}
