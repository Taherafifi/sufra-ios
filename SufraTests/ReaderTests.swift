import XCTest
@testable import Sufra

/// The two new readers: the purchase sentence, and the handover arithmetic.
final class ReaderTests: XCTestCase {

    func testReadsASentenceTheWayItIsWritten() throws {
        let parsed = try XCTUnwrap(SentenceParser.parse("اشتريت خمسة كيلو طماطم بخمسين جنيه"))
        XCTAssertEqual(parsed.qty, 5, accuracy: 0.001)
        XCTAssertEqual(parsed.unit, "كيلو")
        XCTAssertEqual(parsed.item, "طماطم")
        XCTAssertEqual(parsed.total, 50, accuracy: 0.001)
    }

    func testReadsDigitsToo() throws {
        let parsed = try XCTUnwrap(SentenceParser.parse("اشتريت 12 كيلو أرز بـ 480 جنيه"))
        XCTAssertEqual(parsed.qty, 12, accuracy: 0.001)
        XCTAssertEqual(parsed.item, "أرز")
        XCTAssertEqual(parsed.total, 480, accuracy: 0.001)
    }

    func testLeavesWhatItCannotReadAlone() throws {
        XCTAssertNil(SentenceParser.parse(""))
        XCTAssertNil(SentenceParser.parse("كلام من غير أرقام"))
        // a quantity with no price is still a reading worth having
        let partial = try XCTUnwrap(SentenceParser.parse("اشتريت 3 كيلو بصل"))
        XCTAssertEqual(partial.qty, 3, accuracy: 0.001)
        XCTAssertEqual(partial.item, "بصل")
    }

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    func testCashInHandIsCustodyPlusAnOldShortage() throws {
        let d = try doc("""
        {"per":3,"cl":[
          {"k":"adv","who":"محمود","a":120,"d":"2026-12-14","p":3},
          {"k":"ret","who":"محمود","a":20,"d":"2026-12-15","p":3},
          {"k":"adv","who":"محمود","a":40,"d":"2026-12-15","p":3,"sg":"2026-12-15","note":"عجز عدّ الخزنة"}
        ]}
        """)
        // 120 − 20 custody, plus the 40 old cash shortage
        XCTAssertEqual(HandoverEngine.cashInHand(d, "محمود"), 140, accuracy: 0.001)
        XCTAssertEqual(HandoverEngine.cashInHand(d, "سيد"), 0, accuracy: 0.001)
    }

    /// A cash shortage is recorded as a custody advance in his name, so it is already inside
    /// his custody balance. What is in his hand is that balance, once.
    func testAShortageIsNotCountedTwice() throws {
        let d = try doc("""
        {"per":3,"cl":[{"k":"adv","who":"محمود","a":40,"d":"2026-12-15","p":3,"sg":"2026-12-15","note":"عجز عدّ الخزنة"}]}
        """)
        XCTAssertEqual(HandoverEngine.cashInHand(d, "محمود"), 40, accuracy: 0.001,
                       "forty pounds of shortage, not eighty")
        XCTAssertEqual(HandoverEngine.oldShortage(d, "محمود"), 40, accuracy: 0.001)
    }

    func testAHandoverReadsBackWithItsDifference() throws {
        let d = try doc("""
        {"per":3,"hand":[
          {"id":"h1","from":"محمود","to":"سيد","d":"2026-12-15","expected":140,"given":100,
           "reason":"مصروف مش مسجل","kind":"officer"}
        ]}
        """)
        let rows = HandoverEngine.rows(d)
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows[0].from, "محمود")
        XCTAssertEqual(rows[0].diff, -40, accuracy: 0.001, "given − expected, so a shortfall is negative")
        XCTAssertEqual(rows[0].reason, "مصروف مش مسجل")
    }
}
