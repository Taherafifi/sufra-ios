import XCTest
@testable import Sufra

/// الباب الأول — الدفعة التانية، النقطة ٤: تسليم الميس (HANDOVER-01).
///
/// الشكل المعتمد في بريف `#efhihn`: **مفيش كتابة مستند من برّه `push`**. التسليم بيبدأ بكتابة
/// المستند من الباب (الختم والحرّاس وتحقق النسخة)، وبعدها نقل الدور. الحالات اللي مش نقل مسؤولية
/// بتقف عند الكتابة.
final class HandoverStepsTests: XCTestCase {

    /// نقل المسؤولية **نداءين بالترتيب**: الحفظ الأول (هو اللي بيكتب المستند)، وبعده نقل الدور.
    /// الجسم الجديد للـRPC مابيكتبش المستند خلاص، فالكتابة لازم تسبقه.
    func testATransferIsTwoCallsAndTheWriteComesFirst() {
        XCTAssertEqual(HandoverTransfer.steps(.transfer(recipient: "u2")),
                       [.writeDocument, .moveRole],
                       "الحفظ الأول وبعده نقل الدور")
    }

    /// لو نقل الدور اترفض: المستند مكتوب والدور ما اتنقلش — والجملة تقول كده بالحرف،
    /// مش «مفيش حاجة اتغيّرت» (دي بقت كذب مع الجسم الجديد).
    func testARefusedRoleMoveSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(HandoverTransfer.refusalMessage("version_conflict"))
        XCTAssertEqual(text, HandoverTransfer.roleNotMovedMessage)
        XCTAssertNotEqual(text, HandoverTransfer.staleMessage)
        XCTAssertTrue(text.contains("اتسجل"), text)
        XCTAssertTrue(text.contains("ما اتنقلش"), text)
    }

    /// المستند اللي بيروح لـ`hand_over` هو نفسه اللي عليه الختم — `p_data` مابيتلمسش ومابيتعادش بناؤه.
    func testThePayloadCarriesTheStampedDocumentVerbatim() throws {
        let base: [String: Any] = ["per": 4]
        let doc = DocSchema.stamped(base, battalionID: "b1")
        let payload = HandoverTransfer.payload(to: "u2", base: 7, data: doc)
        let sent = try XCTUnwrap(payload["p_data"] as? [String: Any])
        XCTAssertEqual(sent["schema"] as? Int, doc["schema"] as? Int)
        XCTAssertEqual(sent["bid"] as? String, "b1", "الختم لازم يوصل للنداء زي ما هو")
        XCTAssertEqual(payload["p_base"] as? Int, 7)
        XCTAssertEqual(payload["p_to"] as? String, "u2")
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
            XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.message(for: refusal)),
                           "\(refusal): كل رفض بعد الحفظ بيقول إن المستند اتسجل والدور ما اتنقلش")
        }
        XCTAssertEqual(HandoverTransfer.refusalMessage("version_conflict"),
                       HandoverTransfer.roleNotMovedMessage)
        XCTAssertNil(HandoverTransfer.refusalMessage("something else entirely"))
    }
}
