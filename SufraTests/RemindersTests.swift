import XCTest
@testable import Sufra

/// التنبيهات: what the phone is asked to repeat, and what it says. The notification centre is not
/// touched here: these are the decisions behind it, so a wrong repeat rule or a wrong line of copy
/// is caught without a phone.
final class RemindersTests: XCTestCase {

    private func reminder(_ kind: Reminder.Kind) throws -> Reminder {
        try XCTUnwrap(Reminders.defaults().first { $0.kind == kind })
    }

    /// The month close rings once a month on the day he picked, at the time he picked, and not
    /// every week.
    func testTheMonthCloseRepeatsOnTheDayHePicked() throws {
        var r = try reminder(.monthClose)
        r.enabled = true
        r.day = 5
        r.hour = 20
        r.minute = 15

        let c = Reminders.components(r)
        XCTAssertEqual(c.day, 5)
        XCTAssertEqual(c.hour, 20)
        XCTAssertEqual(c.minute, 15)
        XCTAssertNil(c.weekday)
    }

    /// The stock review rings once a week on the day he picked, not every day.
    func testTheStockReviewRepeatsOnTheWeekdayHePicked() throws {
        var r = try reminder(.stockReview)
        r.enabled = true
        r.weekday = 3
        r.hour = 18
        r.minute = 0

        let c = Reminders.components(r)
        XCTAssertEqual(c.weekday, 3)
        XCTAssertEqual(c.hour, 18)
        XCTAssertEqual(c.minute, 0)
        XCTAssertNil(c.day)
    }

    /// His own reminder rings every day at its time, so it matches on the time alone.
    func testTheFreeReminderRepeatsEveryDayAtItsTime() throws {
        var r = try reminder(.free)
        r.enabled = true
        r.hour = 9
        r.minute = 5

        let c = Reminders.components(r)
        XCTAssertNil(c.day)
        XCTAssertNil(c.weekday)
        XCTAssertEqual(c.hour, 9)
        XCTAssertEqual(c.minute, 5)
    }

    /// Every month has days 1 to 28, so a day the month close is set on stays inside them.
    func testTheDayStaysInsideAMonthThatHasTwentyEightDays() throws {
        var r = try reminder(.monthClose)
        r.enabled = true

        r.day = 28
        XCTAssertNil(Reminders.problem(r))
        r.day = 29
        XCTAssertNotNil(Reminders.problem(r))
        r.day = 0
        XCTAssertNotNil(Reminders.problem(r))
    }

    /// His own reminder has no meaning without text, so it is refused until he writes one.
    func testAFreeReminderNeedsText() throws {
        var r = try reminder(.free)
        r.enabled = true

        r.body = "   "
        XCTAssertNotNil(Reminders.problem(r))
        r.body = "ادفع فلوس اللحمة"
        XCTAssertNil(Reminders.problem(r))
    }

    /// A reminder he turned off is never a problem: it is simply not scheduled.
    func testATurnedOffReminderIsNotChecked() throws {
        var r = try reminder(.free)
        r.enabled = false
        r.body = ""
        XCTAssertNil(Reminders.problem(r))
    }

    /// Each reminder gets its own identifier, all inside the app's own prefix, so the app clears
    /// its notifications without touching anything else on the phone.
    func testEachReminderHasItsOwnIdentifier() {
        let list = Reminders.defaults()
        let ids = Set(list.map(Reminders.identifier))
        XCTAssertEqual(ids.count, list.count)
        XCTAssertTrue(ids.allSatisfy { $0.hasPrefix(Reminders.idPrefix) })
    }

    /// What is saved comes back the same, in the same order.
    func testTheListComesBackAsItWasSaved() throws {
        var list = Reminders.defaults()
        list[0].enabled = true
        list[0].day = 12
        list[0].hour = 21
        list[0].minute = 45

        let data = try XCTUnwrap(Reminders.data(list))
        XCTAssertEqual(Reminders.load(data), Reminders.ordered(list))
    }

    /// A stored reminder of a kind this version does not know still loads, as his own reminder, so
    /// a note written on a newer phone is not thrown away.
    func testAnUnknownKindStillLoads() {
        let json = """
        [{"id":"x","kind":"somethingElse","enabled":true,"title":"ت","body":"ن","hour":7,"minute":30}]
        """
        let list = Reminders.load(Data(json.utf8))
        XCTAssertEqual(list.count, 1)
        XCTAssertEqual(list[0].kind, .free)
        XCTAssertEqual(list[0].hour, 7)
        XCTAssertEqual(list[0].minute, 30)
    }

    /// Nothing stored yet, or something unreadable, gives him the three reminders to start from.
    func testNothingStoredGivesTheThreeDefaults() {
        let kinds: [Reminder.Kind] = [.monthClose, .stockReview, .free]
        XCTAssertEqual(Reminders.load(nil).map(\.kind), kinds)
        XCTAssertEqual(Reminders.load(Data("not a list".utf8)).map(\.kind), kinds)
        XCTAssertEqual(Reminders.load(Reminders.data([])).map(\.kind), kinds)
    }

    /// The three he starts with are off: nothing rings until he turns it on.
    func testTheDefaultsAreAllOff() {
        XCTAssertTrue(Reminders.defaults().allSatisfy { !$0.enabled })
    }

    /// The line under each reminder says when it will ring, in his own words.
    func testTheSummaryReadsInArabic() throws {
        var close = try reminder(.monthClose)
        close.day = 5
        close.hour = 20
        close.minute = 0
        XCTAssertEqual(Reminders.summary(close), "كل شهر يوم 5 · 8:00 م")

        var stock = try reminder(.stockReview)
        stock.weekday = 7
        stock.hour = 18
        stock.minute = 30
        XCTAssertEqual(Reminders.summary(stock), "كل السبت · 6:30 م")

        var free = try reminder(.free)
        free.hour = 9
        free.minute = 5
        XCTAssertEqual(Reminders.summary(free), "كل يوم · 9:05 ص")
    }

    /// His own reminder can be a one-off: the phone is asked not to repeat it, and the line under
    /// it says «مرة واحدة» instead of «كل يوم».
    func testAOneOffReminderDoesNotRepeat() throws {
        var r = try reminder(.free)
        r.enabled = true
        r.hour = 9
        r.minute = 30
        r.body = "كلّم المورد"
        XCTAssertTrue(Reminders.repeats(r))
        XCTAssertEqual(Reminders.summary(r), "كل يوم · 9:30 ص")

        r.once = true
        XCTAssertFalse(Reminders.repeats(r))
        XCTAssertEqual(Reminders.summary(r), "مرة واحدة · 9:30 ص")
        XCTAssertEqual(Reminders.components(r).hour, 9)
        XCTAssertEqual(Reminders.components(r).minute, 30)
        XCTAssertNil(Reminders.problem(r))
    }

    /// The month close and the stock review come back whatever the flag says: coming back is the
    /// whole point of them.
    func testTheMonthlyAndWeeklyRemindersAlwaysRepeat() throws {
        var close = try reminder(.monthClose)
        close.once = true
        XCTAssertTrue(Reminders.repeats(close))
        var stock = try reminder(.stockReview)
        stock.once = true
        XCTAssertTrue(Reminders.repeats(stock))
    }

    /// A reminder stored before the one-off option existed reads as a repeating one.
    func testAStoredReminderWithoutTheOneOffFieldStillRepeats() throws {
        let json = #"[{"id":"free","kind":"free","enabled":true,"title":"تنبيه","body":"x","hour":9,"minute":0}]"#
        let list = try JSONDecoder().decode([Reminder].self, from: Data(json.utf8))
        let r = try XCTUnwrap(list.first)
        XCTAssertFalse(r.once)
        XCTAssertTrue(Reminders.repeats(r))
    }

    /// Times read the way he says them: noon is 12 م and midnight is 12 ص.
    func testTheClockReadsNoonAndMidnightRight() {
        XCTAssertEqual(Reminders.clock(12, 0), "12:00 م")
        XCTAssertEqual(Reminders.clock(0, 5), "12:05 ص")
        XCTAssertEqual(Reminders.clock(13, 40), "1:40 م")
        XCTAssertEqual(Reminders.clock(23, 59), "11:59 م")
        XCTAssertEqual(Reminders.weekdayName(1), "الأحد")
        XCTAssertEqual(Reminders.weekdayName(7), "السبت")
    }
}
