import XCTest
@testable import Sufra

/// تحية الرئيسية: القاعدة اللي التطبيق بيرسمها، والساعات اللي على حدودها.
final class HomeGreetingTests: XCTestCase {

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

    func testTheDateUsesTheCalendarsHour() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Africa/Cairo")!
        // لحظة ثابتة؛ الساعة بتتقرا من التقويم اللي بيتاخد في الاعتبار المنطقة الزمنية
        let morning = Date(timeIntervalSince1970: 1_795_000_200)
        let hour = calendar.component(.hour, from: morning)
        XCTAssertEqual(HomeGreeting.line(at: morning, name: "طاهر", calendar: calendar),
                       HomeGreeting.greeting(hour: hour) + " يا طاهر")
    }
}
