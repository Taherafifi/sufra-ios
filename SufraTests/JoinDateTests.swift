import XCTest
@testable import Sufra

/// «داخل الميس من يوم»: the day a man joined, and the things that read it — his days, his weight in
/// the monthly-average pools, and whether the meal base seats him.
final class JoinDateTests: XCTestCase {

    private func doc(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    /// A document written before the field existed has no `from` on any officer: every man counts
    /// from the start of the period, so his days are the whole period — whatever it has run.
    func testAManWithNoJoinDateServedTheWholePeriod() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-01","officers":[{"id":"o1","name":"أ"}]}"#)
        let o = d.officers[0]
        XCTAssertEqual(o.from, "")
        XCTAssertEqual(JoinDate.periodDays(d, today: "2026-12-15"), 15, accuracy: 0.001)
        XCTAssertEqual(JoinDate.servedDays(d, o, today: "2026-12-15"), 15, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, o, today: "2026-12-15"), 1, accuracy: 0.001)
        XCTAssertTrue(JoinDate.joined(o, by: "2026-12-01"))
    }

    /// Joined on the 10th of a period that opened on the 1st and has run to the 15th: six of the
    /// fifteen days it actually ran, so six fifteenths of a full share.
    func testAMidMonthJoinerCountsFromHisDay() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-01","officers":[{"id":"o1","name":"أ","from":"2026-12-10"}]}"#)
        let o = d.officers[0]
        XCTAssertEqual(JoinDate.servedDays(d, o, today: "2026-12-15"), 6, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, o, today: "2026-12-15"), 6.0 / 15.0, accuracy: 0.0001)
        XCTAssertFalse(JoinDate.joined(o, by: "2026-12-09"))
        XCTAssertTrue(JoinDate.joined(o, by: "2026-12-10"))
        XCTAssertTrue(JoinDate.joined(o, by: "2026-12-15"))
    }

    /// الطول هو اللي الفترة قعدته فعلًا، مش طول الشهر التقويمي: فترة فتحت ١٠ وبتتقرا ٢٥ عدّت
    /// ١٦ يوم، وفبراير مش ٣١.
    func testThePeriodLengthIsWhatItRanNotTheCalendarMonth() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-10","officers":[]}"#)
        XCTAssertEqual(JoinDate.periodDays(d, today: "2026-12-25"), 16, accuracy: 0.001)
        let feb = try doc(#"{"per":3,"perStart":"2026-02-01","officers":[]}"#)
        XCTAssertEqual(JoinDate.periodDays(feb, today: "2026-02-10"), 10, accuracy: 0.001)
        XCTAssertEqual(JoinDate.periodDays(feb, today: "2026-02-28"), 28, accuracy: 0.001)
    }

    /// فترة بتعدّي حدود شهر: من ٢٨ ديسمبر لـ٥ يناير عدّت **٩** أيام — مش ٣١ ولا ٥. دي أسوأ حالة
    /// للباج القديم، لأن الطول كان بيتقري من الشهر اللي الفترة بدأت فيه (ديسمبر = ٣١).
    func testAPeriodThatCrossesAMonthBoundaryCountsItsOwnDays() throws {
        let d = try doc("""
        {"per":3,"perStart":"2026-12-28",
         "officers":[{"id":"o1","name":"أ"},{"id":"o2","name":"ب","from":"2027-01-01"}]}
        """)
        XCTAssertEqual(JoinDate.periodDays(d, today: "2027-01-05"), 9, accuracy: 0.001)
        // اللي انضم أول يناير خدم ٥ من ٩ — ٢٨ و٢٩ و٣٠ و٣١ كانوا قبله
        XCTAssertEqual(JoinDate.servedDays(d, d.officers[1], today: "2027-01-05"), 5, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, d.officers[1], today: "2027-01-05"), 5.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual(JoinDate.weight(d, d.officers[0], today: "2027-01-05"), 1, accuracy: 0.001)
    }

    /// آخر يوم في الشهر والنهاردة أول الشهر اللي بعده: **يومين**، مش شهرين.
    func testTheLastDayAndTheFirstOfTheNextMonthAreTwoDays() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-31","officers":[]}"#)
        XCTAssertEqual(JoinDate.periodDays(d, today: "2027-01-01"), 2, accuracy: 0.001)
    }

    /// يوم قبل ما الفترة تبدأ: مفيش طول، والوزن بيرجع لواحد زي مستند من غير تاريخ بداية.
    func testADayBeforeThePeriodHasNoLength() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-10","officers":[{"id":"o1","name":"أ","from":"2026-12-01"}]}"#)
        XCTAssertEqual(JoinDate.periodDays(d, today: "2026-12-09"), 0, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, d.officers[0], today: "2026-12-09"), 1, accuracy: 0.001)
    }

    /// A date before the period is a full period, not more than one.
    func testAJoinDateBeforeThePeriodIsTheWholePeriod() throws {
        let d = try doc(#"{"per":3,"perStart":"2026-12-01","officers":[{"id":"o1","name":"أ","from":"2026-11-01"}]}"#)
        XCTAssertEqual(JoinDate.servedDays(d, d.officers[0], today: "2026-12-15"), 15, accuracy: 0.001)
        XCTAssertEqual(JoinDate.weight(d, d.officers[0], today: "2026-12-15"), 1, accuracy: 0.001)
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
