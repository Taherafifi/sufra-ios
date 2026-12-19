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

    /// A figure the app cannot read is refused by name, not written as zero: on this field zero is
    /// a drawer somebody counted, so a typo written as zero would be a count of an empty drawer and
    /// the close would gate on it (decision 44: a number it does not understand is not zero).
    func testATypedCountThatIsNotANumberIsRefused() {
        XCTAssertEqual(CashCount.typed("1250") ?? -1, 1250, accuracy: 0.001)
        XCTAssertEqual(CashCount.typed("1,250.5") ?? -1, 1250.5, accuracy: 0.001)
        XCTAssertEqual(CashCount.typed("12\u{066B}5") ?? -1, 12.5, accuracy: 0.001,
                       "the Arabic decimal separator the keyboard writes")
        XCTAssertEqual(CashCount.typed(" 0 ") ?? -1, 0, accuracy: 0.001,
                       "a zero he typed himself is a count")
        XCTAssertNil(CashCount.typed("12a"))
        XCTAssertNil(CashCount.typed(""))
        XCTAssertNil(CashCount.typed("   "))
        XCTAssertNil(CashCount.typed("-5"), "a drawer cannot hold less than nothing")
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

    // MARK: - a count only stands for the drawer it counted

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// A drawer with one payment out of it on 2026-12-10, in the period that opened on 2026-12-01.
    private let fixture = """
    {"per":3,"perStart":"2026-12-01","cash0":1000,
     "officers":[{"id":"o1","name":"محمود","req":100}],
     "pays":[{"id":"p1","o":"o1","a":250,"d":"2026-12-10","name":"محمود"}]}
    """

    func testACountWithNoMovementAfterItStands() throws {
        let d = try doc(fixture)
        let raw = CashCount.recorded([:], value: 750, day: "2026-12-12", at: 0, period: 3)
        XCTAssertNil(CashCount.problem(raw, doc: d, today: "2026-12-18"))
    }

    /// A count from the start of the month with a movement after it is not this drawer: the close
    /// would carry a figure that stopped being true the day the money moved.
    func testAMovementAfterTheCountMakesItStale() throws {
        let d = try doc(fixture)
        let raw = CashCount.recorded([:], value: 1000, day: "2026-12-05", at: 0, period: 3)
        let problem = try XCTUnwrap(CashCount.problem(raw, doc: d, today: "2026-12-18"))
        XCTAssertTrue(problem.contains("بعد العدّ"), problem)
        XCTAssertTrue(problem.contains("2026-12-10"), problem)
    }

    /// The last month's count is not this month's drawer, even when no money moved since.
    func testACountFromAnotherPeriodDoesNotStandForThisOne() throws {
        let d = try doc(fixture)
        let raw = CashCount.recorded([:], value: 1000, day: "2026-12-12", at: 0, period: 2)
        let problem = try XCTUnwrap(CashCount.problem(raw, doc: d, today: "2026-12-18"))
        XCTAssertTrue(problem.contains("فترة تانية"), problem)
    }

    /// A figure with no day on it cannot be told apart from one taken before the last movement.
    func testACountWithNoDayIsNotRead() throws {
        let d = try doc(fixture)
        let problem = try XCTUnwrap(CashCount.problem(["count": 1000], doc: d, today: "2026-12-18"))
        XCTAssertTrue(problem.contains("مش مكتوب معاه يوم"), problem)
    }

    func testNoCountAtAllSaysSo() throws {
        let d = try doc(fixture)
        let problem = try XCTUnwrap(CashCount.problem([:], doc: d, today: "2026-12-18"))
        XCTAssertTrue(problem.contains("لسه مفيش عدّ"), problem)
    }
}
