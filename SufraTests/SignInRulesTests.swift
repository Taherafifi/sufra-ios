import XCTest
@testable import Sufra

/// شاشة الدخول: الحاجات اللي مايصحّش تتطلب ولا تتفتح.
final class SignInRulesTests: XCTestCase {

    /// بند ١٨٧: «نسيت كلمة السر؟» والخانة فاضية.
    /// السيناريو: المستخدم داس «نسيت كلمة السر؟» قبل ما يكتب إيميل. قبل الإصلاح الزرار كان شغال،
    /// والنداء بيروح بإيميل فاضي ويرجع برسالة «اكتب الإيميل الأول»، يعني زرار بيوعد بشيء وهو مش
    /// فاتح. المطلوب: الزرار مقفول والخانة فاضية.
    func testTheResetButtonIsClosedWhileTheEmailFieldIsEmpty() {
        XCTAssertFalse(SignInRules.resetReady(""))
        XCTAssertFalse(SignInRules.resetReady("   "))
        XCTAssertTrue(SignInRules.resetReady("a@b.c"))
    }
}
