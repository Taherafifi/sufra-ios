import XCTest
@testable import Sufra

/// باب ٢ — البند ٤: ساعة متقدمة يوم = تحذير قبل أي كتابة.
///
/// الاتجاهين في مكان واحد: ساعة الجهاز **ورا** أحدث حركة في الدفتر (كانت موجودة)، وساعة الجهاز
/// **قدام** ساعة السيرفر (جديدة). مرجع التقدم رأس `Date` من آخر رد، ومفيش مرجع في الديمو (صفر
/// شبكة) فما بتتنطقش جملة هناك.
@MainActor
final class ClockSkewTests: XCTestCase {

    private func raw(at millis: Double) -> [String: Any] {
        ["per": 4, "pays": [["id": "p1", "a": 10, "d": "2026-12-10", "at": millis]]]
    }

    func testAClockADayBehindTheBookWarns() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // الساعة **ورا** الدفتر يعني آخر حركة في الدفتر متأخرة عن ساعة الجهاز: الحركة اللي كتبها
        // جهاز مظبوط بتبان في المستقبل من هنا. اللي في الماضي معناه العكس (الساعة قدام الدفتر).
        let twoDaysAhead = (now.timeIntervalSince1970 + 2 * 24 * 3600) * 1000
        let sentence = AppModel.clockBehindSentence(raw: raw(at: twoDaysAhead), now: now)
        XCTAssertFalse(sentence.isEmpty, "ساعة ورا الدفتر يومين لازم تقول جملة")
    }

    func testASecondBehindIsNotWorthASentence() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        // ثانية واحدة قدام الدفتر هي الحالة العادية (نائب كتب قبل ثانية وجهازي متأخر ثانية)،
        // فالجملة ما تتنطقش. الثابت ده على الاتجاه اللي الكود بيقيسه، مش على العكس.
        let oneSecondAhead = (now.timeIntervalSince1970 + 1) * 1000
        XCTAssertTrue(AppModel.clockBehindSentence(raw: raw(at: oneSecondAhead), now: now).isEmpty)
    }

    func testAClockADayAheadOfTheServerWarns() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let server = now.addingTimeInterval(-2 * 24 * 3600)
        let sentence = AppModel.clockAheadSentence(serverDate: server, now: now)
        XCTAssertFalse(sentence.isEmpty, "ساعة قدام السيرفر يومين لازم تقول جملة")
        XCTAssertTrue(sentence.contains("قدام"))
    }

    func testTheSameDayIsNotWarned() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertTrue(AppModel.clockAheadSentence(serverDate: now.addingTimeInterval(-3600),
                                                  now: now).isEmpty)
    }

    func testNoServerDateIsNoAheadSentence() {
        // الديمو صفر شبكة: مفيش رأس `Date`، فمفيش ادعاء عن الساعة
        XCTAssertTrue(AppModel.clockAheadSentence(serverDate: nil,
                                                  now: Date(timeIntervalSince1970: 1_800_000_000)).isEmpty)
    }

    func testTheCombinedSentencePutsTheBookFirst() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let twoDaysAhead = (now.timeIntervalSince1970 + 2 * 24 * 3600) * 1000
        let sentence = AppModel.clockSentence(raw: raw(at: twoDaysAhead),
                                              serverDate: now.addingTimeInterval(-3 * 24 * 3600),
                                              now: now)
        XCTAssertTrue(sentence.contains("ورا"), "لما الاتنين ينطبقوا، اللي بيقول الحقيقة عن الدفتر الأول")
    }

    func testTheHTTPDateHeaderIsRead() {
        XCTAssertNotNil(AppModel.httpDate("Mon, 28 Dec 2026 22:00:00 GMT"))
        XCTAssertNil(AppModel.httpDate("مش تاريخ"))
    }
}
