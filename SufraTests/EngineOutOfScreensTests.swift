import XCTest
@testable import Sufra

/// بند ٢٤٩: منطق فلوس الشاشات يطلع من الشاشات ويتختبر.
///
/// `HandoverEngine` و`OpeningRules` كانوا جوّه ملفات SwiftUI، فمحدش يقدر يختبرهم إلا على جهاز.
/// بقوا ملفين Foundation، ودخلوا البوابة — والتست ده بيثبت إن اللي انتقل هو نفسه اللي كان.
final class EngineOutOfScreensTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// اللي في إيده = رصيد عهدته، والاسم الفاضي مالوش رصيد (مش مجموع كل الصفوف بلا اسم).
    func testCashInHandIsHisCustodyAndAnEmptyNameIsNobody() throws {
        let d = try doc("""
        {"per":3,"cash0":0,
         "cl":[{"id":"c1","k":"adv","who":"محمود","a":300,"d":"2026-12-01","p":3},
               {"id":"c2","k":"ret","who":"محمود","a":100,"d":"2026-12-02","p":3}]}
        """)
        XCTAssertEqual(HandoverEngine.cashInHand(d, "محمود"), 200, accuracy: 0.001)
        XCTAssertEqual(HandoverEngine.cashInHand(d, "  "), 0, accuracy: 0.001,
                       "an empty pick is not every nameless row added together")
        XCTAssertEqual(HandoverEngine.cashInHand(d, "سيد"), 0, accuracy: 0.001)
    }

    /// قواعد البداية: مقفولة، أو كاش سالب، أو الطرفين مش متساويين — كل واحدة بسببها.
    func testTheOpeningRulesSayWhyItCannotBeFixed() {
        XCTAssertTrue(OpeningRules.canFix(cash: 0, gap: 0, locked: false))
        XCTAssertFalse(OpeningRules.canFix(cash: 0, gap: 0, locked: true))
        XCTAssertFalse(OpeningRules.canFix(cash: -1, gap: 0, locked: false))
        XCTAssertFalse(OpeningRules.canFix(cash: 0, gap: 5, locked: false))

        XCTAssertTrue(OpeningRules.reason(cash: 0, gap: 0, locked: true).contains("اتقفلت"))
        XCTAssertTrue(OpeningRules.reason(cash: -1, gap: 0, locked: false).contains("بالسالب"))
        XCTAssertTrue(OpeningRules.reason(cash: 0, gap: 5, locked: false).contains("5"))
        XCTAssertEqual(OpeningRules.reason(cash: 0, gap: 0, locked: false), "")
    }
}
