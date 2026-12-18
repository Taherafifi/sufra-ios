import XCTest
@testable import Sufra

/// ١٢٧ — شات فاضي بيتقري «مفيش رد من السيرفر».
///
/// السيناريو (اتكتب قبل الكود): `chatMessages()` بترجع `[]` لما السيرفر يرد بقايمة فاضية ولما
/// الطلب يفشل، وفحص الجهاز كان بيترجم الاتنين لـ«مفيش رد من السيرفر». المطلوب: رد فاضي = اتصال
/// شغال ومفيش رسائل؛ والفشل الحقيقي بس هو اللي بياخد «مفيش رد».
final class DeviceCheckNetTests: XCTestCase {

    func testAnEmptyChatIsAnAnswer() {
        let line = DeviceCheckNet.line(answered: true, count: 0, seconds: 1.2)
        XCTAssertEqual(line.level, "ok", line.detail)
        XCTAssertFalse(line.detail.contains("مفيش رد"), line.detail)
        XCTAssertTrue(line.detail.contains("مفيش رسائل"), line.detail)
    }

    func testNoAnswerAtAllIsAFailure() {
        let line = DeviceCheckNet.line(answered: false, count: 0, seconds: 30)
        XCTAssertEqual(line.level, "bad")
        XCTAssertTrue(line.detail.contains("مفيش رد من السيرفر"), line.detail)
    }

    func testASlowAnswerWarnsAndAFastOneDoesNot() {
        XCTAssertEqual(DeviceCheckNet.line(answered: true, count: 3, seconds: 1.5).level, "ok")
        XCTAssertEqual(DeviceCheckNet.line(answered: true, count: 3, seconds: 7.5).level, "warn")
    }
}
