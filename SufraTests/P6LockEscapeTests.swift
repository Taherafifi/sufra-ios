import XCTest
@testable import Sufra

/// ٢٢٩ — شاشة القفل بتحبس المستخدم بره التطبيق.
///
/// السيناريو (اتكتب قبل الكود): على جهاز بصمة وشه مش بترد، أو التحقق علّق من غير رد، لازم يفضل
/// فيه طريق للدخول: يا التحقق يرجع، يا الزرار يرجع يتداس، يا «ادخل بكلمة السر». العيب: التحقق
/// اللي مابيرجعش كان بيسيب `busy` شغال، والزرار الوحيد على الشاشة مقفول، والشاشة مالهاش أي مخرج
/// غير لو المحاولة رجعت بفشل من غير قفل جهاز.
///
/// **متحقَّق بترتيب الحالة بس، مش بدوسة.** الديمو مابيقفلش التطبيق أصلًا
/// (`AppLock.shouldLock` بترجع false للديمو)، فمفيش UI test بيشوف شاشة القفل. اللي بيتغطى هنا
/// القاعدة (إمتى بنقول إن التحقق علّق)؛ وإن الزرار بقى في كل الخطوات بيتشاف في الكود مش في تست.
final class P6LockEscapeTests: XCTestCase {

    func testAVerificationThatNeverAnswersIsStuck() {
        XCTAssertTrue(AppLock.attemptStuck(secondsWaiting: AppLock.attemptDeadline))
        XCTAssertTrue(AppLock.attemptStuck(secondsWaiting: AppLock.attemptDeadline + 60),
                      "اللي عدّى المدة يبقى معلّق، مش مستني أكتر")
    }

    func testAShortWaitIsNotStuck() {
        XCTAssertFalse(AppLock.attemptStuck(secondsWaiting: 0))
        XCTAssertFalse(AppLock.attemptStuck(secondsWaiting: AppLock.attemptDeadline - 1),
                       "قبل المدة لسه بنستنى الرد، مش بنقطع عليه")
    }

    func testTheDeadlineIsHalfAMinute() {
        XCTAssertEqual(AppLock.attemptDeadline, 30,
                       "نص دقيقة كفاية لوش أو قفل جهاز، وأقل من إنه يفضل قاعد مستني")
    }
}
