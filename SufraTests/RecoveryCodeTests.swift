import XCTest
@testable import Sufra

/// بند ٢٣٧: الاسترجاع بكود من مسؤول الكتيبة — الشكل، والفحص قبل النداء، وترجمة الرفض.
final class RecoveryCodeTests: XCTestCase {

    /// الكود بيتقرا زي أكواد الدعوات: شرطات ومسافات وأرقام عربية مش بتفرق.
    func testTheCodeIsReadWhateverItLooksLike() {
        XCTAssertEqual(RecoveryCode.normalise("abcd-efgh-2345"), "ABCDEFGH2345")
        XCTAssertEqual(RecoveryCode.normalise(" ٢٣٤٥٦٧٨٩ABCD "), "23456789ABCD")
    }

    /// الفحص قبل النداء: كود ناقص، كلمة سر قصيرة، وكلمتين مش زي بعض.
    func testTheFormIsCheckedBeforeTheServerIsTouched() {
        XCTAssertEqual(RecoveryCode.problem(code: "", password: "12345678", confirm: "12345678"),
                       "اكتب الكود اللي خده من مسؤول الكتيبة.")
        XCTAssertEqual(RecoveryCode.problem(code: "ABCD", password: "12345678", confirm: "12345678"),
                       "الكود 12 حرف ورقم، والمكتوب 4.")
        XCTAssertEqual(RecoveryCode.problem(code: "ABCDEFGH2345", password: "123", confirm: "123"),
                       "كلمة السر الجديدة لازم 8 حروف على الأقل.")
        XCTAssertEqual(RecoveryCode.problem(code: "ABCDEFGH2345", password: "12345678", confirm: "12345679"),
                       "كلمتين السر مش زي بعض.")
        XCTAssertNil(RecoveryCode.problem(code: "ABCDEFGH2345", password: "12345678", confirm: "12345678"))
    }

    /// كل رفض من السيرفر ليه جملة، واللي مش معروف بيرجع nil عشان الشاشة تعرض نص السيرفر.
    func testEveryServerRefusalHasItsOwnSentence() {
        for code in ["code_not_found", "code_used", "code_expired", "code_burned",
                     "too_many_tries", "password_too_short", "user_not_found", "code_required"] {
            XCTAssertNotNil(RecoveryCode.serverMessage(code), code + " needs a sentence")
        }
        XCTAssertNil(RecoveryCode.serverMessage("something_else"))
        XCTAssertTrue(RecoveryCode.serverMessage("code_used")!.contains("مرة واحدة"))
    }

    /// وررفض الإصدار من جهة المسؤول.
    func testTheManagerSideRefusals() {
        XCTAssertEqual(RecoveryCode.issueMessage("not_manager"), "إصدار الكود ده لمسؤول الكتيبة بس.")
        XCTAssertEqual(RecoveryCode.issueMessage("not_in_battalion"), "العضو ده مش في كتيبتك.")
        XCTAssertNil(RecoveryCode.issueMessage("other"))
        XCTAssertTrue(RecoveryCode.issueNote("سيد").contains("سيد"))
    }

    // MARK: - ٢٨٨: الرد الجديد `{ok, reason}` بدل الاستثناء

    private func reply(_ json: String) -> String? {
        RecoveryCode.refusal(fromReply: Data(json.utf8))
    }

    /// العضو المفصول بيرجع بجملته العربية، والكود المستعمل كمان.
    func testTheNewReplyIsReadAsARefusal() {
        XCTAssertEqual(reply(#"{"ok":false,"reason":"member_discharged"}"#),
                       "الحساب ده مش نشط (اتفصل). كلّم مسؤول الكتيبة.")
        XCTAssertTrue((reply(#"{"ok":false,"reason":"code_used"}"#) ?? "").contains("مرة واحدة"))
    }

    /// `ok: true` = نجاح، ورد مش معروف السبب بياخد الجملة العامة.
    func testASuccessAndAnUnknownReason() {
        XCTAssertNil(reply(#"{"ok":true}"#), "ok:true معناه نجاح مش رفض")
        XCTAssertEqual(reply(#"{"ok":false,"reason":"something_new"}"#),
                       "مش عارفين نغيّر كلمة السر دلوقتي. جرّب تاني.")
        XCTAssertEqual(reply(#"{"ok":false}"#),
                       "مش عارفين نغيّر كلمة السر دلوقتي. جرّب تاني.")
    }

    /// نسخة سيرفر قديمة بترمي استثناء: الرد مش JSON، والـclient القديم كان بيقراها من الـcatch
    /// ويعتبرها نجاح. ما يتقلبش رفض دلوقتي.
    func testAnOldServerReplyIsNotReadAsARefusal() {
        XCTAssertNil(reply("{\"code\":\"P0001\",\"message\":\"code_not_found\"}"),
                     "الرد ده جاي من نسخة قديمة — الشاشة بتقراه من الـcatch")
        XCTAssertNil(reply(""), "رد فاضي مش رفض")
    }
}
