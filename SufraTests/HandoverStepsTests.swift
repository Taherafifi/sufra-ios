import XCTest
@testable import Sufra

/// الباب الأول — الدفعة التانية، النقطة ٤: تسليم الميس (HANDOVER-01).
///
/// الشكل المعتمد في بريف `#efhihn`: **مفيش كتابة مستند من برّه `push`**. التسليم بيبدأ بكتابة
/// المستند من الباب (الختم والحرّاس وتحقق النسخة)، وبعدها نقل الدور. الحالات اللي مش نقل مسؤولية
/// بتقف عند الكتابة.
final class HandoverStepsTests: XCTestCase {

    /// نقل المسؤولية: كتابة المستند الأول، وبعدها نقل الدور — مش العكس.
    func testATransferWritesTheDocumentBeforeItMovesTheRole() {
        XCTAssertEqual(HandoverTransfer.steps(.transfer(recipient: "u2")),
                       [.writeDocument, .moveRole])
    }

    /// التسليم اللي مش نقل مسؤولية بيكتب المستند بس.
    func testADocumentOnlyHandoverWritesTheDocumentAndStops() {
        XCTAssertEqual(HandoverTransfer.steps(.documentOnly(HandoverTransfer.notOwnerReason)),
                       [.writeDocument])
    }

    /// التوجيه زي ما هو: صاحب الكتيبة بس هو اللي بينقل المسؤولية، ولازم حساب مستلم.
    func testOnlyAnOwnerWithARecipientAccountMovesTheRole() {
        if case .transfer = HandoverTransfer.route(callerRole: Authority.owner, recipientUserID: "u2") {}
        else { XCTFail("صاحب الكتيبة مع حساب مستلم لازم ينقل المسؤولية") }

        if case .documentOnly = HandoverTransfer.route(callerRole: Authority.deputy, recipientUserID: "u2") {}
        else { XCTFail("النائب ما بيسلّمش") }

        if case .documentOnly = HandoverTransfer.route(callerRole: Authority.owner, recipientUserID: nil) {}
        else { XCTFail("من غير حساب مستلم مفيش نقل مسؤولية") }
    }

    /// الأربعة اللي السيرفر بيرفضهم ليهم جمل بالعربي، مش كود إنجليزي على الشاشة.
    func testEveryServerRefusalHasItsOwnSentence() {
        for refusal in HandoverTransfer.Refusal.allCases {
            let text = HandoverTransfer.refusalMessage("error: " + refusal.rawValue)
            XCTAssertEqual(text, HandoverTransfer.message(for: refusal), "\(refusal)")
        }
        XCTAssertEqual(HandoverTransfer.refusalMessage("version_conflict"),
                       HandoverTransfer.staleMessage)
        XCTAssertNil(HandoverTransfer.refusalMessage("something else entirely"))
    }
}
