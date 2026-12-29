import XCTest
@testable import Sufra

/// بند ٢٣٢: كود الدعوة ما يتجرّبش بلا حد.
/// السيناريو: حد بيدوّر على كود كتيبة شغال، والتطبيق بيبعت `code_kind` مع كل محاولة، مفيش عدّاد
/// ومفيش استنى. المطلوب: عشرين محاولة غلط في الساعة تقفل المحاولة من التطبيق، وكود صح يصفّر
/// العدّاد. الحد الحقيقي على السيرفر، وده اللي في التطبيق.
/// العدد اتغيّر من ١٠ لـ٢٠ بقرار مصدره مش ممسوك («وحّد التطبيق على 20 محاولة»)، ومطابق لحد
/// السيرفر — والتست بيقيس الحدّ نفسه مش الرقم المكتوب.
final class CodeAttemptsTests: XCTestCase {

    private var defaults: UserDefaults!
    private let suite = "sufra.tests.codeattempts"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// الرقم نفسه مثبّت: الرجوع لـ١٠ لازم يبقى أحمر، مش يفضل أخضر لأن التست بيلف على الحدّ.
    /// (ملاحظة المراجعة ٢.)
    func testTheLimitIsTwentyAttempts() {
        XCTAssertEqual(CodeAttempts.maxTries, 20, "الحد عشرين — قرار وحّد التطبيق على ٢٠ محاولة")
    }

    func testTwentyWrongCodesInAnHourLockTheField() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var state = (tries: 0, firstAt: Optional<Date>.none)
        for i in 1...CodeAttempts.maxTries {
            state = CodeAttempts.afterWrong(tries: state.tries, firstAt: state.firstAt, now: t0)
            XCTAssertEqual(CodeAttempts.locked(tries: state.tries, firstAt: state.firstAt, now: t0),
                           i >= CodeAttempts.maxTries, "locked from the twentieth")
        }
    }

    func testTheLockLiftsWithTheWindow() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertFalse(CodeAttempts.locked(tries: CodeAttempts.maxTries, firstAt: t0,
                                           now: t0.addingTimeInterval(CodeAttempts.window + 1)))
        XCTAssertTrue(CodeAttempts.locked(tries: CodeAttempts.maxTries, firstAt: t0,
                                          now: t0.addingTimeInterval(60)))
    }

    /// النافذة بتتحسب من أول محاولة، ومحاولة بعد ما النافذة تعدّي بتبدأ نافذة جديدة.
    func testTheWindowStartsAtTheFirstWrongCode() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        let step = CodeAttempts.afterWrong(tries: 7, firstAt: t0.addingTimeInterval(-CodeAttempts.window - 10), now: t0)
        XCTAssertEqual(step.tries, 1, "a stale window starts again")
        XCTAssertEqual(step.firstAt, t0)
    }

    /// كود صح بيصفّر العدّاد.
    func testAGoodCodeClearsTheCount() {
        CodeAttempts.record(tries: 4, firstAt: Date(), defaults)
        CodeAttempts.clear(defaults)
        XCTAssertEqual(CodeAttempts.tries(defaults), 0)
        XCTAssertNil(CodeAttempts.firstAt(defaults))
        XCTAssertFalse(CodeAttempts.lockedNow(defaults))
    }
}
