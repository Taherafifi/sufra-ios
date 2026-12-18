import XCTest
@testable import Sufra

/// الإعدادات اللي هي قرار، مش رقم.
final class ConfigTests: XCTestCase {

    /// بند ٢٤٢: الكابتشا مقفولة بقرار، والـREADME كان بيقول العكس.
    /// السيناريو: واحد بيقرا الـREADME عشان يعرف هل الدخول محتاج Turnstile، فيلاقي مكتوب «محمي
    /// بكابتشا»، والكود مش بيبعت توكن ولا بيفتح web view. المطلوب: النص والكود يقولوا نفس الحاجة،
    /// والقرار ده مقفول في تست عشان لو حد فتحها يبقى عارف إنه بيرجع في قرار.
    func testCaptchaIsOffByDecision() {
        XCTAssertFalse(Config.captchaRequired,
                       "the Supabase project has the toggle off; turning it on is a decision, not a fix")
    }
}
