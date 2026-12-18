import XCTest
@testable import Sufra

/// سؤال الأمان: الوعد اللي تحت الخانة، واللي بيتخزن على السيرفر.
final class SecurityKeyTests: XCTestCase {

    /// بند ١٩٠: النص بيوعد بـ٨ حروف والزرار مش بيتحقق.
    /// السيناريو: المستخدم كتب جواب «قطة» (٣ حروف) وداس «احفظ السؤال». قبل الإصلاح الزرار كان مفتوح،
    /// والرفض كان بييجي بعد الدوس. المطلوب: نفس القاعدة اللي النص بيوعد بيها، والزرار يقفل عليها.
    func testTheAnswerLengthIsCheckedBeforeTheButtonOpens() {
        XCTAssertEqual(SecurityKeyCrypto.answerProblem("قطة"), "الجواب لازم 8 حروف على الأقل.")
        XCTAssertEqual(SecurityKeyCrypto.answerProblem("   "), "الجواب لازم 8 حروف على الأقل.")
        XCTAssertNil(SecurityKeyCrypto.answerProblem("سبع تمانية تسعة"))
        XCTAssertNil(SecurityKeyCrypto.answerProblem("  12345678  "),
                     "spaces around it are trimmed before the count")
    }

    /// بند ٢٥٠ (التشفير): النص المشفّر بيتفتح بالمفتاح الصح بس.
    /// السيناريو: الجواب اتخزن مشفّر، وبعدين حد جرّب يفتحه بجواب تاني. المطلوب: الفتح يفشل، ومفيش
    /// «قريب من الصح»، ومفيش نص ناقص بيرجع.
    func testTheBlobOpensWithTheRightAnswerOnly() throws {
        let salt = SecurityKeyCrypto.makeSalt()
        // ١٠٠٠ لفّة في التست مش ٦٠٠ ألف: نفس الكود، والفرق في التكلفة بس
        let right = try XCTUnwrap(SecurityKeyCrypto.deriveKey(answer: "سبع تمانية", salt: salt, iterations: 1_000))
        let wrong = try XCTUnwrap(SecurityKeyCrypto.deriveKey(answer: "تمانية سبع", salt: salt, iterations: 1_000))
        let payload = SecurityKeyCrypto.payload(email: "a@b.c", password: "s3cret")
        let sealed = try XCTUnwrap(SecurityKeyCrypto.seal(payload, key: right))
        XCTAssertEqual(SecurityKeyCrypto.open(nonce: sealed.nonce, cipher: sealed.cipher, key: right), payload)
        XCTAssertNil(SecurityKeyCrypto.open(nonce: sealed.nonce, cipher: sealed.cipher, key: wrong),
                     "a wrong answer does not decrypt")
        XCTAssertNil(SecurityKeyCrypto.open(nonce: sealed.nonce, cipher: sealed.cipher + "AAAA", key: right),
                     "a tampered blob does not decrypt")
        let split = try XCTUnwrap(SecurityKeyCrypto.split(payload))
        XCTAssertEqual(split.email, "a@b.c")
        XCTAssertEqual(split.password, "s3cret")
        XCTAssertNil(SecurityKeyCrypto.split("no newline here"), "the payload needs both halves")
    }

    /// ألفين لفّة هي اللي السيرفر بيقبلها، والمفتاح المحلي ٦٠٠ ألف: الرقم ده مش تفصيلة، لو نزل
    /// التخمين بيبقى رخيص.
    func testTheDerivationCostIsTheOneWeCommittedTo() {
        XCTAssertEqual(SecurityKeyCrypto.iterations, 600_000)
        XCTAssertEqual(SecurityKeyCrypto.minAnswerLength, 8)
    }

    /// الجواب بيتطبّع قبل الاشتقاق، فحالة الحروف ومسافات زيادة مش بتخلي جوابين.
    func testTheAnswerIsNormalisedBeforeItIsCounted() {
        XCTAssertEqual(SecurityKeyCrypto.normalise("  Cairo   West "), "cairo west")
        XCTAssertNil(SecurityKeyCrypto.answerProblem("ABCDEFGH"))
    }
}
