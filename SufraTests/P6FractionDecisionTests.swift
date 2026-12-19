import XCTest
@testable import Sufra

/// ١٨١ — «قرار تفريغ قبل التحصيل» من غير زرار.
///
/// السيناريو (اتكتب قبل الكود): في التحصيل، ضابط واقف عليه ١٠٠٫٥٠ جنيه. الشاشة بتقول «محتاجين
/// قرار تفريغ» وبس. المطلوب: زرار يفتح القرار، واللي جواه يقول الكسر اللي بيتفرّغ واللي هيتحصّل بعده.
final class P6FractionDecisionTests: XCTestCase {

    private var men: [(id: String, name: String, standing: Double)] {
        [("a", "أحمد", 100.50), ("b", "محمود", 75), ("c", "سيد", 42.25)]
    }

    func testOnlyTheMenWithAFractionAreInTheDecision() {
        let rows = FractionDecision.rows(men)
        XCTAssertEqual(rows.map { $0.id }, ["a", "c"], "اللي على جنيه صحيح مالوش كسر يتفرّغ")
    }

    func testWhatIsDroppedAndWhatIsCollectedAfter() {
        let rows = FractionDecision.rows(men)
        XCTAssertEqual(rows[0].dropped, 0.5, accuracy: 0.005)
        XCTAssertEqual(rows[0].after, 100, accuracy: 0.005)
        XCTAssertEqual(rows[1].dropped, 0.25, accuracy: 0.005)
        XCTAssertEqual(rows[1].after, 42, accuracy: 0.005)
        XCTAssertEqual(FractionDecision.total(rows), 0.75, accuracy: 0.005)
    }

    func testTheDecisionFillsTheEmptyBoxesOnly() {
        let rows = FractionDecision.rows(men)
        let filled = FractionDecision.fill(rows, into: ["c": "40"])
        XCTAssertEqual(filled["a"], "100")
        XCTAssertEqual(filled["c"], "40", "اللي كتبه بإيده هو قراره")
    }

    func testTheLineNamesTheCountAndTheMoney() {
        let text = FractionDecision.summary(FractionDecision.rows(men))
        XCTAssertTrue(text.contains("2"))
        XCTAssertTrue(text.contains("0.75"))
    }
}
