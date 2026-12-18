import XCTest
@testable import Sufra

/// ١٦٤ — طلبات السداد بتكذب في سبب غياب الإيصال.
///
/// السيناريو (اتكتب قبل الكود): أي خطأ فيه كلمة expired (جلسة، توكن، إيصال) كان بيترجم لـ«الصورة
/// اتمسحت بعد ٧ أيام». المطلوب: الصورة تتقال بس لما الخطأ نفسه عن الإيصال؛ والجلسة تتقال جلسة.
final class PaymentErrorTextTests: XCTestCase {

    func testAnExpiredSessionIsNotAnExpiredPhoto() {
        let line = PaymentsEngine.serverMessage("jwt expired")
        XCTAssertFalse(line.contains("الصورة"), line)
        XCTAssertTrue(line.contains("الجلسة"), line)
    }

    func testAnExpiredProofIsSaidAsThePhoto() {
        let line = PaymentsEngine.serverMessage("proof_expired")
        XCTAssertTrue(line.contains("الصورة اتمسحت"), line)
    }

    func testTheKnownRefusalsKeepTheirWording() {
        XCTAssertTrue(PaymentsEngine.serverMessage("duplicate key").contains("اتبعت قبل كده"))
        XCTAssertEqual(PaymentsEngine.serverMessage("not_pending"), PaymentsEngine.notPending)
        XCTAssertEqual(PaymentsEngine.serverMessage("not_manager"), PaymentsEngine.notManager)
    }

    func testAnUnknownFailureDoesNotInventACause() {
        let line = PaymentsEngine.serverMessage("boom")
        XCTAssertFalse(line.contains("الصورة"), line)
        XCTAssertFalse(line.contains("الجلسة"), line)
    }
}
