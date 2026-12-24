import XCTest
@testable import Sufra

/// تحية الرئيسية وتاريخه: القاعدة اللي التطبيق بيرسمها، والساعات اللي على حدودها،
/// وإن التاريخ من ساعة التليفون مش من يوم الدفتر.
final class HomeGreetingTests: XCTestCase {

    private func calendar(_ zone: String) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone)!
        return c
    }

    private func moment(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int,
                        zone: String) -> Date {
        calendar(zone).date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    // MARK: التحية

    func testMorningRunsFromFiveToEleven() {
        for hour in 5...11 {
            XCTAssertEqual(HomeGreeting.greeting(hour: hour), "صباح الخير", "الساعة \(hour)")
        }
    }

    func testEverythingElseIsEvening() {
        for hour in [0, 1, 4, 12, 13, 17, 20, 23] {
            XCTAssertEqual(HomeGreeting.greeting(hour: hour), "مساء الخير", "الساعة \(hour)")
        }
    }

    func testTheBoundariesAreNotOffByOne() {
        XCTAssertEqual(HomeGreeting.greeting(hour: 4), "مساء الخير", "٤ ليل")
        XCTAssertEqual(HomeGreeting.greeting(hour: 5), "صباح الخير", "٥ الصبح")
        XCTAssertEqual(HomeGreeting.greeting(hour: 11), "صباح الخير", "١١ الضهر")
        XCTAssertEqual(HomeGreeting.greeting(hour: 12), "مساء الخير", "١٢ بالضهر")
    }

    func testTheGreetingReadsTheCalendarsHour() {
        let cairo = calendar("Africa/Cairo")
        let afternoon = moment(2026, 12, 23, 13, 37, zone: "Africa/Cairo")
        XCTAssertEqual(HomeGreeting.greeting(at: afternoon, calendar: cairo), "مساء الخير")
        let earlyMorning = moment(2026, 12, 23, 7, 5, zone: "Africa/Cairo")
        XCTAssertEqual(HomeGreeting.greeting(at: earlyMorning, calendar: cairo), "صباح الخير")
    }

    func testTheSunShinesInTheMorningAndTheMoonAfterIt() {
        for hour in 5...11 {
            XCTAssertEqual(HomeGreeting.symbol(hour: hour), "sun.max.fill", "الساعة \(hour)")
        }
        for hour in [0, 1, 4, 12, 15, 20, 23] {
            XCTAssertEqual(HomeGreeting.symbol(hour: hour), "moon.fill", "الساعة \(hour)")
        }
    }

    // MARK: الاسم

    func testTheNameIsAddedAfterYa() {
        XCTAssertEqual(HomeGreeting.line(hour: 8, name: "طاهر"), "صباح الخير يا طاهر")
        XCTAssertEqual(HomeGreeting.line(hour: 19, name: "محمود"), "مساء الخير يا محمود")
    }

    func testABlankNameLeavesTheGreetingAlone() {
        XCTAssertEqual(HomeGreeting.line(hour: 8, name: ""), "صباح الخير")
        XCTAssertEqual(HomeGreeting.line(hour: 8, name: "   "), "صباح الخير")
        XCTAssertEqual(HomeGreeting.line(hour: 19, name: "\n "), "مساء الخير")
    }

    func testTheNameIsTrimmedNotDropped() {
        XCTAssertEqual(HomeGreeting.line(hour: 8, name: "  طاهر  "), "صباح الخير يا طاهر")
    }

    // MARK: التاريخ

    func testTodayKeyIsTheDaysOwnDate() {
        let cairo = calendar("Africa/Cairo")
        let afternoon = moment(2026, 12, 23, 13, 37, zone: "Africa/Cairo")
        XCTAssertEqual(HomeGreeting.todayKey(afternoon, calendar: cairo), "2026-12-23")
    }

    func testTodayKeyFollowsTheDevicesZoneNotUTC() {
        // ٢٢:٣٠ UTC = ٠٠:٣٠ تاني يوم في القاهرة
        let lateEvening = moment(2026, 12, 23, 22, 30, zone: "UTC")
        XCTAssertEqual(HomeGreeting.todayKey(lateEvening, calendar: calendar("UTC")), "2026-12-23")
        XCTAssertEqual(HomeGreeting.todayKey(lateEvening, calendar: calendar("Africa/Cairo")),
                       "2026-12-24")
    }

    /// الهيدر بياخد يوم الدفتر مش يوم الجهاز: ٢٢:٣٠ UTC = ٠٠:٣٠ تاني يوم في القاهرة، والدفتر
    /// بيكتب ٢٤ — فالهيدر لازم يقول ٢٤ كمان، وإلا يبقى هيدر ٢٣ وتقفيل ٢٤ في نفس الجلسة.
    func testTheHeaderDayIsTheBooksDayNotTheDevices() {
        let lateEvening = moment(2026, 12, 23, 22, 30, zone: "UTC")
        XCTAssertEqual(HomeGreeting.bookKey(lateEvening), "2026-12-24")
        XCTAssertEqual(HomeGreeting.todayKey(lateEvening, calendar: calendar("UTC")), "2026-12-23",
                       "ساعة الجهاز تفضل زي ما هي — التحية عليها")
    }

    func testTodayKeyPadsTheMonthAndTheDay() {
        let cairo = calendar("Africa/Cairo")
        XCTAssertEqual(HomeGreeting.todayKey(moment(2026, 1, 5, 9, 0, zone: "Africa/Cairo"),
                                             calendar: cairo), "2026-01-05")
    }
}
