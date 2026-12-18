import XCTest
@testable import Sufra

/// جرد الخزنة: the counted figure as a fact on the document, with the day and the period it was
/// taken in. The field on دفتر الخزنة used to be screen state only, so the figure was gone the
/// moment the screen closed and the month close waited for a count nobody could record.
final class CashCountTests: XCTestCase {

    func testACountIsAFigureWithADayAndAPeriod() {
        let doc = CashCount.recorded([:], value: 1234.567, day: "2026-12-18",
                                     at: 1_766_000_000_000, period: 3)
        XCTAssertEqual(CashCount.value(doc) ?? -1, 1234.57, accuracy: 0.001, "to the piastre")
        XCTAssertEqual(CashCount.day(doc), "2026-12-18")
        XCTAssertEqual(CashCount.period(doc) ?? -1, 3, accuracy: 0.001)
        XCTAssertEqual(CashCount.at(doc) ?? 0, 1_766_000_000_000, accuracy: 0.5)
    }

    /// Zero is a count: an empty drawer is a drawer somebody counted. A document with no figure on
    /// it is not zero, it is a drawer nobody has counted, and the two have to read differently.
    func testZeroIsACountAndNoCountIsNotZero() {
        let zero = CashCount.recorded([:], value: 0, day: "2026-12-18", at: 1, period: 3)
        XCTAssertEqual(CashCount.value(zero) ?? -1, 0, accuracy: 0.001)
        XCTAssertNil(CashCount.value([:]))
        XCTAssertNil(CashCount.value(["count": ""]), "the close clears the figure to an empty string")
        XCTAssertNil(CashCount.value(["count": NSNull()]))
    }

    /// A count written by the web app, or by a build before the day was kept, still reads as a
    /// figure: the extra keys are ours, and the number does not depend on them.
    func testACountWrittenWithoutTheExtraKeysStillReads() {
        XCTAssertEqual(CashCount.value(["count": 250]) ?? -1, 250, accuracy: 0.001)
        XCTAssertEqual(CashCount.value(["count": "1,250"]) ?? -1, 1250, accuracy: 0.001)
        XCTAssertEqual(CashCount.day(["count": 250]), "")
        XCTAssertNil(CashCount.period(["count": 250]))
        XCTAssertNil(CashCount.at(["count": 250]))
    }
}
