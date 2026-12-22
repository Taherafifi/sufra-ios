import XCTest
@testable import Sufra

/// الباب الأول — التسليم: **كل كود رفض بيطلع من `hand_over` ليه جملته العربية**، واللي بيوصل
/// للشاشة هو الجملة مش الكود. امتحان لكل كود، عشان لو واحد رجع نص عام أو إنجليزي يتقفش بالاسم.
///
/// الكودات من جسم `hand_over` المسجّل: `hand_over_not_signed_in` · `hand_over_self` ·
/// `hand_over_caller_ambiguous` · `hand_over_caller_not_owner` · `hand_over_caller_inactive` ·
/// `hand_over_recipient_missing` · `hand_over_recipient_inactive` · `version_conflict`.
final class HandoverRefusalTests: XCTestCase {

    /// الجملة اللي بتظهر للكود ده، أو nil لو ما اتترجمش.
    private func sentence(_ code: String) -> String? {
        HandoverTransfer.refusalMessage("error: " + code)
    }

    /// الجملة عربية ومفهومة ومش الكود الخام.
    private func check(_ code: String, _ text: String, file: StaticString = #filePath,
                       line: UInt = #line) {
        XCTAssertFalse(text.contains(code), "الكود الخام مابيوصلش للشاشة: \(text)", file: file, line: line)
        XCTAssertFalse(text.contains("hand_over_"), "مفيش كود خام في الجملة: \(text)", file: file, line: line)
        XCTAssertTrue(text.range(of: "\\p{Arabic}", options: .regularExpression) != nil,
                      "الجملة عربية: \(text)", file: file, line: line)
        XCTAssertGreaterThan(text.count, 20, "جملة مفهومة مش كلمة: \(text)", file: file, line: line)
    }

    func testNotSignedInHasItsOwnSentence() throws {
        let text = try XCTUnwrap(sentence("hand_over_not_signed_in"))
        XCTAssertEqual(text, HandoverTransfer.message(for: .notSignedIn))
        check("hand_over_not_signed_in", text)
        XCTAssertTrue(text.contains("دخول"), text)
    }

    func testHandingToYourselfHasItsOwnSentence() throws {
        let text = try XCTUnwrap(sentence("hand_over_self"))
        XCTAssertEqual(text, HandoverTransfer.selfTargetMessage)
        check("hand_over_self", text)
    }

    func testAmbiguousCallerHasItsOwnSentence() throws {
        let text = try XCTUnwrap(sentence("hand_over_caller_ambiguous"))
        XCTAssertEqual(text, HandoverTransfer.message(for: .callerAmbiguous))
        check("hand_over_caller_ambiguous", text)
    }

    func testANonOwnerCallerHasItsOwnSentence() throws {
        let text = try XCTUnwrap(sentence("hand_over_caller_not_owner"))
        XCTAssertEqual(text, HandoverTransfer.message(for: .callerNotOwner))
        check("hand_over_caller_not_owner", text)
        XCTAssertTrue(text.contains("صاحب الكتيبة"), text)
    }

    func testAnInactiveCallerHasItsOwnSentence() throws {
        let text = try XCTUnwrap(sentence("hand_over_caller_inactive"))
        XCTAssertEqual(text, HandoverTransfer.message(for: .callerInactive))
        check("hand_over_caller_inactive", text)
    }

    func testAMissingRecipientHasItsOwnSentence() throws {
        let text = try XCTUnwrap(sentence("hand_over_recipient_missing"))
        XCTAssertEqual(text, HandoverTransfer.recipientMissingMessage)
        check("hand_over_recipient_missing", text)
    }

    func testAnInactiveRecipientHasItsOwnSentence() throws {
        let text = try XCTUnwrap(sentence("hand_over_recipient_inactive"))
        XCTAssertEqual(text, HandoverTransfer.message(for: .recipientInactive))
        check("hand_over_recipient_inactive", text)
    }

    /// الحالة اللي بعد الحفظ: المستند اتسجل والدور ما اتنقلش — جملتها غير جملة الحفظ.
    func testAVersionConflictAfterTheSaveSaysTheDocumentWasSavedAndTheRoleDidNotMove() throws {
        let text = try XCTUnwrap(sentence("version_conflict"))
        XCTAssertEqual(text, HandoverTransfer.roleNotMovedMessage)
        XCTAssertNotEqual(text, HandoverTransfer.staleMessage)
        check("version_conflict", text)
        XCTAssertTrue(text.contains("اتسجل"), text)
        XCTAssertTrue(text.contains("ما اتنقلش"), text)
    }

    /// مفيش كودين بنفس الجملة: كل واحد ليه جملته، مش نص عام واحد للكل.
    func testNoTwoCodesShareASentence() {
        let sentences = HandoverTransfer.Refusal.allCases.map { HandoverTransfer.message(for: $0) }
        XCTAssertEqual(Set(sentences).count, sentences.count, "كل كود ليه جملته")
        XCTAssertFalse(sentences.contains(HandoverTransfer.roleNotMovedMessage),
                       "جملة تعارض النسخة مش جملة كود تاني")
    }
}
