import XCTest
@testable import Sufra

/// الإعدادات اللي هي قرار، مش رقم.
final class ConfigTests: XCTestCase {

    /// بند ٢٤٢: الكابتشا مقفولة بقرار، والـREADME كان بيقول العكس.
    /// السيناريو: واحد بيقرا الـREADME عشان يعرف هل الدخول محتاج Turnstile، فيلاقي مكتوب «محمي
    /// بكابتشا»، والكود مش بيبعت توكن ولا بيفتح web view. المطلوب: النص والكود يقولوا نفس الحاجة،
    /// والقرار ده مقفول في تست عشان لو حد فتحها يبقى عارف إنه بيرجع في قرار.
    /// بند ١٢٨: الرسالة تقول الحقيقة عن الكتابة، مش وعد.
    /// السيناريو: بناء Codemagic بيحط `SufraAllowProductionWrites = true`، ولو `SUFRA_TEST_BATTALION`
    /// موجود كمان بيحط كتيبة اختبار. ساعتها الكتيبة المثبّتة هي اللي بتحكم، فالكتيبة الحقيقية
    /// بتترفض، والشاشة كانت بتقول «الكتابة مفتوحة للكتيبة الحقيقية» بمجرد ما العلم يبقى true.
    func testTheWriteModeSaysWhyNotJustWhether() {
        XCTAssertEqual(Config.writeMode(battalionID: "b1", testBattalion: "", productionAllowed: true),
                       .allowed)
        XCTAssertEqual(Config.writeMode(battalionID: "b1", testBattalion: "", productionAllowed: false),
                       .readOnly)
        XCTAssertEqual(Config.writeMode(battalionID: "test-1", testBattalion: "test-1", productionAllowed: true),
                       .allowed)
        XCTAssertEqual(Config.writeMode(battalionID: "b1", testBattalion: "test-1", productionAllowed: true),
                       .pinnedToTestBattalion("test-1"),
                       "the flag is on, the pinned battalion still refuses this one")
        XCTAssertEqual(Config.writeMode(battalionID: "demo", testBattalion: "test-1", productionAllowed: false),
                       .demo)
        XCTAssertEqual(Config.writeMode(battalionID: "", testBattalion: "", productionAllowed: true),
                       .readOnly)
    }

    func testCaptchaIsOffByDecision() {
        XCTAssertFalse(Config.captchaRequired,
                       "the Supabase project has the toggle off; turning it on is a decision, not a fix")
    }
}
