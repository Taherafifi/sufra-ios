import XCTest
@testable import Sufra

/// السجل: the read-only change log. The rules come from the web app's
/// vchanges(): empty lines are dropped, newest first, grouped by day, and the
/// filter lists the officers plus whoever actually wrote a line.
final class LogEngineTests: XCTestCase {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Africa/Cairo") ?? .current
        return c
    }()

    /// 2026-12-15 10:00 Cairo
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 10)) ?? Date()
    }

    private func stamp(_ day: Int, _ hour: Int, _ minute: Int) -> Double {
        let d = calendar.date(from: DateComponents(year: 2026, month: 12, day: day,
                                                   hour: hour, minute: minute)) ?? Date()
        return d.timeIntervalSince1970 * 1000
    }

    private func doc(_ log: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: Data("""
        {"per":3,
         "officers":[{"id":"o1","name":"محمود","ph":"0100"},{"id":"o2","name":"سيد"}],
         "log":\(log)}
        """.utf8))
    }

    func testNewestFirstAndEmptyLinesDropped() throws {
        let d = try doc("""
        [{"t":\(stamp(15, 9, 0)),"u":"طاهر","a":"تسجيل مشتريات أرز 800"},
         {"t":\(stamp(15, 11, 30)),"u":"طاهر","a":"تقفيل اليوم"},
         {"t":\(stamp(14, 20, 0)),"u":"محمود","a":"   "},
         {"t":\(stamp(14, 21, 0)),"u":"محمود","a":"حذف وجبة عشا"}]
        """)
        let entries = LogEngine.entries(d)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries[0].text, "تقفيل اليوم")
        XCTAssertEqual(entries[1].text, "تسجيل مشتريات أرز 800")
        XCTAssertEqual(entries[2].text, "حذف وجبة عشا")
        XCTAssertEqual(LogEngine.timeLabel(entries[0].date, timeZone: calendar.timeZone), "11:30")
    }

    func testGroupedByDayWithTodayAndYesterdayLabels() throws {
        let d = try doc("""
        [{"t":\(stamp(15, 9, 0)),"u":"طاهر","a":"أ"},
         {"t":\(stamp(14, 9, 0)),"u":"طاهر","a":"ب"},
         {"t":\(stamp(12, 9, 0)),"u":"طاهر","a":"ج"}]
        """)
        let days = LogEngine.days(d, author: nil, today: today, calendar: calendar)
        XCTAssertEqual(days.count, 3)
        XCTAssertEqual(days[0].label, "اليوم")
        XCTAssertEqual(days[1].label, "أمس")
        XCTAssertEqual(days[0].entries.count, 1)
        XCTAssertTrue(days[2].label.contains("ديسمبر"), "got \(days[2].label)")
    }

    func testFilterByAuthor() throws {
        let d = try doc("""
        [{"t":\(stamp(15, 9, 0)),"u":"طاهر","a":"أ"},
         {"t":\(stamp(15, 10, 0)),"u":"محمود","a":"ب"}]
        """)
        let all = LogEngine.days(d, author: nil, today: today, calendar: calendar)
        XCTAssertEqual(all.first?.entries.count, 2)
        let only = LogEngine.days(d, author: "محمود", today: today, calendar: calendar)
        XCTAssertEqual(only.count, 1)
        XCTAssertEqual(only.first?.entries.map { $0.text }, ["ب"])
    }

    func testAuthorsAreTheOfficersThenTheWriters() throws {
        let d = try doc("""
        [{"t":\(stamp(15, 9, 0)),"u":"طاهر","a":"أ"}]
        """)
        let names = LogEngine.authors(d)
        XCTAssertTrue(names.contains("محمود"))
        XCTAssertTrue(names.contains("سيد"))
        XCTAssertTrue(names.contains("طاهر"))
        XCTAssertEqual(names, names.sorted())
    }

    func testEmptyAuthorShowsAsNoName() {
        XCTAssertEqual(LogEngine.displayAuthor(""), "بدون اسم")
        XCTAssertEqual(LogEngine.displayAuthor("طاهر"), "طاهر")
    }
}
