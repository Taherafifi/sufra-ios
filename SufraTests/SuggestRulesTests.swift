import XCTest
@testable import Sufra

/// The two boxes on اقتراح, read by the one reader (items 44، 264).
final class SuggestRulesTests: XCTestCase {

    func testTheBoxesAreReadByTheOneReader() {
        XCTAssertEqual(SuggestRules.people("١٢"), 12, "Arabic digits are the same figure")
        XCTAssertEqual(SuggestRules.people("12"), 12)
        XCTAssertEqual(SuggestRules.people("0"), 1, "a preview of nothing is one man")
        XCTAssertEqual(SuggestRules.people("مفيش"), 1,
                       "text that is not a figure previews one man, not a silent zero")
        XCTAssertEqual(SuggestRules.people(""), 1)
    }

    func testTheDaysStopAtAMonthAndNeverAtZero() {
        XCTAssertEqual(SuggestRules.days("40"), 31, "the preview stops at a month")
        XCTAssertEqual(SuggestRules.days("3"), 3)
        XCTAssertEqual(SuggestRules.days("0"), 1)
        XCTAssertEqual(SuggestRules.days("1.234,5"), 1, "the European order is refused here too")
        XCTAssertEqual(SuggestRules.days(""), 1)
    }
}
