import XCTest
@testable import Sufra

/// ٢٠٣ — الصورة إلزامية والزرار مقفول من غير ما حد يقول.
///
/// السيناريو (اتكتب قبل الكود): في «سداد بإيصال تحويل»، الزرار مقفول على تلات شروط (مبلغ، صورة،
/// إرسال) ومابيقولش ليه. المطلوب: سطر جنب الزرار يقول أول حاجة ناقصة، بالترتيب اللي الفورم بيتقري
/// بيه.
final class P6PaymentSendGateTests: XCTestCase {

    func testAnEmptyAmountIsTheFirstThingSaid() {
        XCTAssertEqual(PaymentSendGate.blocked(sending: false, amount: 0, hasProof: false),
                       PaymentsEngine.needAmount)
        XCTAssertEqual(PaymentSendGate.blocked(sending: false, amount: 0, hasProof: true),
                       PaymentsEngine.needAmount, "المبلغ قبل الصورة في ترتيب الفورم")
    }

    func testThePhotoIsWhatItWaitsForNext() {
        XCTAssertEqual(PaymentSendGate.blocked(sending: false, amount: 250, hasProof: false),
                       PaymentsEngine.needProof)
    }

    func testACompleteFormHasNothingToSay() {
        XCTAssertNil(PaymentSendGate.blocked(sending: false, amount: 250, hasProof: true))
    }

    func testWhileSendingItSaysSo() {
        XCTAssertEqual(PaymentSendGate.blocked(sending: true, amount: 250, hasProof: true),
                       "الطلب بيتبعت...")
    }
}
