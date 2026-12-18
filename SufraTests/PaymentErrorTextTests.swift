import XCTest
@testable import Sufra

/// ١٦٤ — طلبات السداد بتكذب في سبب غياب الإيصال.
///
/// السيناريو (اتكتب قبل الكود): أي خطأ فيه كلمة expired (جلسة، توكن، إيصال) كان بيترجم لـ«الصورة
/// اتمسحت بعد ٧ أيام». المطلوب: الصورة تتقال بس لما الخطأ نفسه عن الإيصال؛ والجلسة تتقال جلسة.
final class PaymentErrorTextTests: XCTestCase {

    func testAnExpiredSessionIsNotAnExpiredPhoto() {
        let line = AppModel.paymentMessage("jwt expired")
        XCTAssertFalse(line.contains("الصورة"), line)
        XCTAssertTrue(line.contains("الجلسة"), line)
    }

    func testAnExpiredProofIsSaidAsThePhoto() {
        let line = AppModel.paymentMessage("proof_expired")
        XCTAssertTrue(line.contains("الصورة اتمسحت"), line)
    }

    func testTheKnownRefusalsKeepTheirWording() {
        XCTAssertTrue(AppModel.paymentMessage("duplicate key").contains("اتبعت قبل كده"))
        XCTAssertEqual(AppModel.paymentMessage("not_pending"), PaymentsEngine.notPending)
        XCTAssertEqual(AppModel.paymentMessage("not_manager"), PaymentsEngine.notManager)
    }

    func testAnUnknownFailureDoesNotInventACause() {
        let line = AppModel.paymentMessage("boom")
        XCTAssertFalse(line.contains("الصورة"), line)
        XCTAssertFalse(line.contains("الجلسة"), line)
    }
}
