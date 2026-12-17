import XCTest
@testable import Sufra

/// «داخل الميس من يوم»: the day a man joined, and the things that read it — his days, his weight in
/// the monthly-average pools, and whether the meal base seats him.
final class JoinDateTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// A document written before the field existed has no `from` on any officer: every man counts
    /// from the start of the period, and the month reads exactly as it did.
    func testAManWithNoJoinDateServedTheWholePeriod() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-01","officers":[{"id":"o1","name":"أ"}]}"#)
        let o = d.officers[0]
        XCTAssertEqual(o.from, "")
        XCTAssertEqual(JoinDate.periodDays(d), 31, accuracy: 0.001)
        XCTAssertEqual(JoinDate.servedDays(d, o), 31, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, o), 1, accuracy: 0.001)
        XCTAssertTrue(JoinDate.joined(o, by: "2026-12-01"))
    }

    /// Joined on the 15th of a 31-day month: 17 days, and the 17/31 weight the share is built on.
    func testAMidMonthJoinerCountsFromHisDay() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-01","officers":[{"id":"o1","name":"أ","from":"2026-12-15"}]}"#)
        let o = d.officers[0]
        XCTAssertEqual(JoinDate.servedDays(d, o), 17, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, o), 17.0 / 31.0, accuracy: 0.0001)
        XCTAssertFalse(JoinDate.joined(o, by: "2026-12-14"))
        XCTAssertTrue(JoinDate.joined(o, by: "2026-12-15"))
        XCTAssertTrue(JoinDate.joined(o, by: "2026-12-31"))
    }

    /// A date before the period is a full period, not more than one.
    func testAJoinDateBeforeThePeriodIsTheWholePeriod() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-01","officers":[{"id":"o1","name":"أ","from":"2026-11-01"}]}"#)
        XCTAssertEqual(JoinDate.servedDays(d, d.officers[0]), 31, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, d.officers[0]), 1, accuracy: 0.001)
    }

    /// No period start on the document: nothing to count against, so every man weighs one.
    func testAPeriodWithNoStartLeavesEveryWeightAtOne() throws {
        let d = try doc(#"{"per":3,"officers":[{"id":"o1","name":"أ","from":"2026-12-15"}]}"#)
        XCTAssertEqual(JoinDate.periodDays(d), 0, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, d.officers[0]), 1, accuracy: 0.001)
    }

    /// The meal base: a man who joined on the 15th is not seated at the meals before it, and a man
    /// with no date is seated from the first day.
    func testTheMealBaseCountsFromTheDayHeJoined() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-01",
         "officers":[{"id":"o1","name":"أ"},
                     {"id":"o2","name":"ب","from":"2026-12-15"}]}
        """)
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-10", "l"), ["o1"])
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-15", "l"), ["o1", "o2"])
        XCTAssertEqual(AttendanceEngine.expected(d, "2026-12-20", "l"), ["o1", "o2"])
    }
}
