import XCTest
@testable import Sufra

/// الدخول بسؤال الأمان: العدّاد عايش على الجهاز، وبيعدّ الجواب الغلط بس.
final class RecoveryLockTests: XCTestCase {

    private var defaults: UserDefaults!
    private let suite = "sufra.tests.recovery"

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// بند ٢٣٠ + باب ٢ البند ٢٢: العدّاد ما بيرجعش صفر لما الشيت يقفل، وحده عشرين محاولة زي السيرفر
    /// (قرار، مصدره مش ممسوك: وحّد التطبيق على ٢٠).
    /// السيناريو: المستخدم غلط خمس مرات، فاتقفلت الشاشة، فقفل التطبيق وفتحه تاني (أو قفل الشيت وفتحه).
    /// قبل الإصلاح العدّاد كان `@State` فكان بيرجع صفر مع كل فتحة، والقفل ما كانش بيقفل حاجة.
    /// المطلوب: العدّاد على الجهاز، والقفل بيفضل قايم لحد ما المهلة تعدّي.
    /// الرقم مثبّت زي أخوه في `CodeAttempts`: ٢٠ مش أي رقم يعدّي.
    func testTheLimitIsTwentyAttempts() {
        XCTAssertEqual(RecoveryLock.maxTries, 20)
    }

    func testTwentyWrongAnswersLockAndTheCountSurvivesReopening() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        var state = (tries: 0, lockedAt: RecoveryLock.lockedAt(defaults))
        for i in 1...RecoveryLock.maxTries {
            state = RecoveryLock.afterWrong(tries: state.tries, now: t0)
            RecoveryLock.record(tries: state.tries, lockedAt: state.lockedAt, defaults)
            XCTAssertEqual(RecoveryLock.locked(tries: state.tries, lockedAt: state.lockedAt, now: t0),
                           i >= RecoveryLock.maxTries, "locked only from the twentieth")
        }
        // المفتاح: القراءة من الجهاز من جديد، زي ما الشاشة بتعمل لما تفتح
        XCTAssertTrue(RecoveryLock.locked(tries: RecoveryLock.tries(defaults),
                                          lockedAt: RecoveryLock.lockedAt(defaults),
                                          now: t0.addingTimeInterval(60)),
                      "closing the sheet and opening it again does not unlock")
        XCTAssertFalse(RecoveryLock.locked(tries: RecoveryLock.tries(defaults),
                                           lockedAt: RecoveryLock.lockedAt(defaults),
                                           now: t0.addingTimeInterval(RecoveryLock.window + 1)),
                       "the window ends it")
    }

    /// العدّاد اللي لسه تحت الحد ما يتصفّرش بمجرد فتح الشاشة: هو محاولات حقيقية.
    func testOpeningTheScreenAgainDoesNotForgetTwoWrongAnswers() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        RecoveryLock.record(tries: 2, lockedAt: nil, defaults)
        RecoveryLock.resetIfExpired(now: t0, defaults)
        XCTAssertEqual(RecoveryLock.tries(defaults), 2)
    }

    /// وبعد ما المهلة تعدّي، القفل يتمسح والعدّاد يبدأ من الأول.
    func testTheLockIsClearedOnceItsWindowHasPassed() {
        let t0 = Date(timeIntervalSince1970: 1_800_000_000)
        RecoveryLock.record(tries: RecoveryLock.maxTries, lockedAt: t0, defaults)
        RecoveryLock.resetIfExpired(now: t0.addingTimeInterval(RecoveryLock.window + 1), defaults)
        XCTAssertEqual(RecoveryLock.tries(defaults), 0)
        XCTAssertNil(RecoveryLock.lockedAt(defaults))
    }

    /// بند ٢٣١: مشكلة شبكة مش محاولة.
    /// السيناريو: الشبكة وقعت وقت الضغط على «ادخل» بسؤال الأمان. قبل الإصلاح أي رسالة راجعة كانت
    /// بتزوّد العدّاد، فعشرين محاولة شبكة بتقفل الشاشة على مستخدم ما غلطش ولا مرة.
    func testOnlyAWrongAnswerCounts() {
        XCTAssertTrue(RecoveryOutcome.wrongAnswer.countsAsWrong)
        XCTAssertFalse(RecoveryOutcome.signedIn.countsAsWrong)
        XCTAssertFalse(RecoveryOutcome.problem("مش عارفين نوصل للسيرفر دلوقتي.").countsAsWrong)
    }
}
