import XCTest
@testable import Sufra

/// بند ٧٢: السياق ما يضيعش بعد تأكيد الإيميل.
/// السيناريو: الحساب اتعمل والسيرفر طلب تأكيد الإيميل. المستخدم قفل التطبيق وفتحه تاني بعد التأكيد،
/// فلقى شاشة دخول مالهاش خانة كود، والكود اللي كان في إيده ضاع مع الشاشة.
/// المطلوب: الكود والمسار والإيميل بيتحفظوا، وبيترجعوا بسطر بيقوله يكمّل بيه.
final class SignUpIntentTests: XCTestCase {

    private var defaults: UserDefaults!
    private let suite = "sufra.tests.signupintent"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    func testAPendingSignUpSurvivesTheAppBeingClosed() {
        let pending = SignUpIntent.Pending(code: "ABCDEFGH1234", mode: "join", email: "a@b.c")
        SignUpIntent.save(pending, defaults)
        XCTAssertEqual(SignUpIntent.load(defaults), pending)
        XCTAssertTrue(SignUpIntent.resumeNote(pending).contains("ABCD-EFGH-1234"))
        XCTAssertTrue(SignUpIntent.resumeNote(pending).contains("a@b.c"))
        SignUpIntent.clear(defaults)
        XCTAssertNil(SignUpIntent.load(defaults), "once the account is in, nothing is pending")
    }
}
