import XCTest
@testable import Sufra

/// الباب الأول — الدفعة التانية، نقطة «`staleVersion`».
///
/// العلم اللي بيفتح بانر «فيه تعديل جديد من حد تاني» وزرار «حمّل الجديد»:
/// (١) بيتفتح من **أي** كاتب بيرفض بنسخة قديمة — الحفظ (`save_data_v2`) والتسليم (`hand_over`)
/// بنفس الكود، و(٢) بيتقفل مع أي تحميل ناجح للمستند، مش من الزرار بس.
final class StaleVersionTests: XCTestCase {

    /// رفض الحفظ بنسخة قديمة بيفتح العلم — بالكود (`PT409`) أو بالسبب (`version_conflict`).
    func testASaveRefusalOfAStaleVersionRaisesTheFlag() {
        var byCode = StaleVersion()
        byCode.refused(code: "PT409", reason: "")
        XCTAssertTrue(byCode.isStale, "PT409 = نسخة قديمة")

        var byReason = StaleVersion()
        byReason.refused(code: nil, reason: "version_conflict")
        XCTAssertTrue(byReason.isStale, "السبب لوحده كفاية")
    }

    /// رفض التسليم بنفس التعارض بيفتح نفس العلم — والجملة اللي بتوصل بتطلب نفس الزرار.
    func testAHandoverRefusalOfAStaleVersionRaisesTheSameFlag() {
        var flag = StaleVersion()
        flag.refused(code: nil, reason: "hand_over: version_conflict")
        XCTAssertTrue(flag.isStale, "رفض hand_over لازم يفتح الزرار زي الحفظ")
        XCTAssertEqual(HandoverTransfer.refusalMessage("version_conflict"),
                       HandoverTransfer.roleNotMovedMessage,
                       "التسليم نداءين: المستند اتسجل والدور ما اتنقلش — والزرار بيتفتح برضه")
    }

    /// تحميل ناجح للمستند بيقفل العلم — مش زرار «حمّل الجديد» بس.
    func testAFreshLoadClearsTheFlag() {
        var flag = StaleVersion()
        flag.refused(code: "PT409", reason: "")
        XCTAssertTrue(flag.isStale)
        flag.loaded()
        XCTAssertFalse(flag.isStale, "المستند نزل، فمفيش حاجة تتحمّل تاني")
    }

    /// رفض تاني (مش تعارض نسخة) مابينزّلش علم مفتوح: البانر بيفضل لحد تحميل ناجح.
    func testAStaleFlagStaysUpThroughALaterRefusal() {
        var flag = StaleVersion()
        flag.refused(code: "PT409", reason: "")
        XCTAssertTrue(flag.isStale)
        flag.refused(code: "PT403", reason: "forbidden")
        XCTAssertTrue(flag.isStale, "رفض تاني مش دليل إن المستند بقى حديث")
        flag.loaded()
        XCTAssertFalse(flag.isStale, "التحميل الناجح بس هو اللي بينزّله")
    }

    /// رفض تاني (مش تعارض نسخة) مابيفتحش العلم من الأصل.
    func testOtherRefusalsLeaveTheFlagDown() {
        var flag = StaleVersion()
        flag.refused(code: "PT403", reason: "forbidden")
        XCTAssertFalse(flag.isStale)
        flag.refused(code: nil, reason: "not_found")
        XCTAssertFalse(flag.isStale)
    }
}
