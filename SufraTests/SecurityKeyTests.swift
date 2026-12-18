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

    /// الجواب بيتطبّع قبل الاشتقاق، فحالة الحروف ومسافات زيادة مش بتخلي جوابين.
    func testTheAnswerIsNormalisedBeforeItIsCounted() {
        XCTAssertEqual(SecurityKeyCrypto.normalise("  Cairo   West "), "cairo west")
        XCTAssertNil(SecurityKeyCrypto.answerProblem("ABCDEFGH"))
    }
}
