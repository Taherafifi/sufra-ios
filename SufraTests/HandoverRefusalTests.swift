import XCTest
@testable import Sufra

/// الباب الأول — التسليم: **كل كود رفض بيطلع من `hand_over` ليه جملته العربية**، واللي بيوصل
/// للشاشة هو الجملة مش الكود.
///
/// وقاعدة تانية فوقها: التسليم نداءين — `push` بيكتب المستند الأول، وبعده الـRPC بينقل الدور.
/// يعني **كل** رفض من السيرفر بيجي بعد ما المستند اتكتب، فكل جملة لازم تقول «المستند اتسجل،
/// والدور ما اتنقلش» — مش `version_conflict` بس. والجمل اللي بتتقال **قبل** الإرسال ما تدّعيش كده.
final class HandoverRefusalTests: XCTestCase {

    private func sentence(_ code: String) -> String? {
        HandoverTransfer.refusalMessage("error: " + code)
    }

    /// الجملة عربية، مش الكود الخام، ومفهومة، وبتحمل الحقيقة.
    private func check(_ code: String, _ text: String, file: StaticString = #filePath,
                       line: UInt = #line) {
        XCTAssertFalse(text.contains(code), "الكود الخام مابيوصلش للشاشة: \(text)", file: file, line: line)
        XCTAssertFalse(text.contains("hand_over_"), "مفيش كود خام في الجملة: \(text)", file: file, line: line)
        XCTAssertTrue(text.range(of: "\\p{Arabic}", options: .regularExpression) != nil,
                      "الجملة عربية: \(text)", file: file, line: line)
        XCTAssertGreaterThan(text.count, 20, "جملة مفهومة مش كلمة: \(text)", file: file, line: line)
        XCTAssertTrue(text.contains(HandoverTransfer.savedNotMoved),
                      "كل رفض بعد الحفظ بيقول الحقيقة: \(text)", file: file, line: line)
    }

    // MARK: - واحد لكل كود (كلهم بعد الحفظ)

    func testNotSignedInSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("hand_over_not_signed_in"))
        XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.message(for: .notSignedIn)))
        check("hand_over_not_signed_in", text)
        XCTAssertTrue(text.contains("دخول"), text)
    }

    func testHandingToYourselfSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("hand_over_self"))
        XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.selfTargetMessage))
        check("hand_over_self", text)
    }

    func testAmbiguousCallerSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("hand_over_caller_ambiguous"))
        XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.message(for: .callerAmbiguous)))
        check("hand_over_caller_ambiguous", text)
    }

    func testANonOwnerCallerSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("hand_over_caller_not_owner"))
        XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.message(for: .callerNotOwner)))
        check("hand_over_caller_not_owner", text)
        XCTAssertTrue(text.contains("صاحب الكتيبة"), text)
    }

    func testAnInactiveCallerSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("hand_over_caller_inactive"))
        XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.message(for: .callerInactive)))
        check("hand_over_caller_inactive", text)
    }

    func testAMissingRecipientSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("hand_over_recipient_missing"))
        XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.recipientMissingMessage))
        check("hand_over_recipient_missing", text)
    }

    func testAnInactiveRecipientSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("hand_over_recipient_inactive"))
        XCTAssertEqual(text, HandoverTransfer.afterSave(HandoverTransfer.message(for: .recipientInactive)))
        check("hand_over_recipient_inactive", text)
    }

    func testAVersionConflictSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("version_conflict"))
        XCTAssertEqual(text, HandoverTransfer.roleNotMovedMessage)
        XCTAssertNotEqual(text, HandoverTransfer.staleMessage)
        check("version_conflict", text)
        XCTAssertTrue(text.contains(HandoverTransfer.staleRoleReason), text)
    }

    // MARK: - القواعد اللي بتحمي القاعدة

    /// مفيش جملة في مسار التسليم بتقول «مفيش حاجة اتغيّرت» — المستند اتكتب خلاص.
    func testNoHandoverRefusalSaysNothingChanged() {
        var all = HandoverTransfer.Refusal.allCases.compactMap { sentence($0.rawValue) }
        all.append(HandoverTransfer.roleNotMovedMessage)
        XCTAssertFalse(all.isEmpty)
        for text in all {
            XCTAssertFalse(text.contains("مفيش حاجة اتغيّرت"), text)
        }
    }

    /// والجمل اللي بتتقال **قبل** الإرسال ما تدّعيش إن المستند اتسجل: مفيش حفظ حصل لسه.
    func testThePreSendSentencesDoNotClaimTheDocumentWasSaved() {
        for reason in [HandoverTransfer.selfTargetMessage, HandoverTransfer.recipientMissingMessage] {
            XCTAssertFalse(reason.contains(HandoverTransfer.savedNotMoved), reason)
            XCTAssertFalse(reason.contains("اتسجل"), reason)
        }
    }

    /// مفيش كودين بنفس الجملة، ومفيش كود من غير جملة.
    func testNoTwoCodesShareASentence() {
        let sentences = HandoverTransfer.Refusal.allCases.map { HandoverTransfer.message(for: $0) }
        XCTAssertEqual(Set(sentences).count, sentences.count, "كل كود ليه جملته")
        XCTAssertFalse(sentences.contains(HandoverTransfer.roleNotMovedMessage),
                       "جملة تعارض النسخة مش جملة كود تاني")
        for refusal in HandoverTransfer.Refusal.allCases {
            XCTAssertNotNil(sentence(refusal.rawValue), "\(refusal.rawValue) من غير جملة")
        }
    }
}
