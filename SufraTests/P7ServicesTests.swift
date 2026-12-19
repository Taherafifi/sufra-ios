import XCTest
@testable import Sufra

/// م٧ — خدمات الجهاز والسيرفر الجانبية: التقليم والإشعارات.
///
/// الاتنين كانوا بينادوا `URLSession` و`UNUserNotificationCenter` على طول، فمفيش تست يقدر
/// يشوف «اتمسح ولا لأ» و«اتجدول ولا لأ». اللي هنا بيسأل الواجهات نفسها، مش الجهاز.
final class P7ServicesTests: XCTestCase {

    // MARK: - ٢٥٥ — تقليم الإيصالات

    /// صورة عدّت مدتها ورفض السيرفر مسحها: بتفضل في المستند، ومابيتشالش غير المؤكد.
    func test255APhotoTheServerRefusedToDeleteStays() {
        let due = ["ph1", "ph2", "ph3"]
        let results = ["ph1": true, "ph2": false, "ph3": true]
        XCTAssertEqual(ReceiptStorage.confirmedDeleted(due, results: results), ["ph1", "ph3"])
    }

    /// رد ناقص: صورة مالهاش نتيجة خالص ماب تتشالش.
    func test255APhotoWithNoAnswerStays() {
        XCTAssertEqual(ReceiptStorage.confirmedDeleted(["ph1", "ph2"], results: ["ph1": true]), ["ph1"])
        XCTAssertTrue(ReceiptStorage.confirmedDeleted(["ph1"], results: [:]).isEmpty)
    }

    // MARK: - ٢٥٥ — جدولة الإشعارات

    private final class FakeCentre: NotificationCentre {
        var pending: [String] = []
        var cancelled: [String] = []
        var added: [ReminderRequest] = []
        var failOn: String?
        var failOnIDs: Set<String> = []

        func pendingIdentifiers() async -> [String] { pending }

        func cancel(_ identifiers: [String]) { cancelled += identifiers }

        func add(_ request: ReminderRequest) async throws {
            if request.id == failOn || failOnIDs.contains(request.id) { throw NSError(domain: "test", code: 1) }
            added.append(request)
        }
    }

    private func reminder(_ id: String, enabled: Bool = true, body: String = "نص") -> Reminder {
        Reminder(id: id, kind: .free, enabled: enabled, title: "تنبيه " + id, body: body,
                 hour: 20, minute: 30)
    }

    /// بيتشال اللي التطبيق جدوله هو بس: أي إشعار تاني على الموبايل مابيتلمسش.
    func test255OnlyOurOwnNotificationsAreCancelled() async {
        let centre = FakeCentre()
        centre.pending = ["sufra.reminder.a", "com.apple.alarm", "sufra.reminder.b"]
        _ = await NotificationScheduler.sync([reminder("a")], centre: centre)
        XCTAssertEqual(centre.cancelled, ["sufra.reminder.a", "sufra.reminder.b"])
    }

    /// اللي مقفول مابيتجدولش، واللي شغال بيتجدول بالمعرّف والوقت بتاعه.
    func test255DisabledRemindersAreNotScheduled() async {
        let centre = FakeCentre()
        _ = await NotificationScheduler.sync([reminder("on"), reminder("off", enabled: false)],
                                             centre: centre)
        XCTAssertEqual(centre.added.map(\.id), ["sufra.reminder.on"])
        XCTAssertEqual(centre.added.first?.components.hour, 20)
        XCTAssertEqual(centre.added.first?.components.minute, 30)
        XCTAssertEqual(centre.added.first?.repeats, true)
    }

    /// تنبيه ناقص (نص فاضي) مابيتجدولش، وما بيرجعش رسالة فشل كدابة.
    func test255AnIncompleteReminderIsSkippedQuietly() async {
        let centre = FakeCentre()
        let problem = await NotificationScheduler.sync([reminder("bad", body: "  ")], centre: centre)
        XCTAssertNil(problem)
        XCTAssertTrue(centre.added.isEmpty)
    }

    /// فشل الجدولة بيرجع سبب بيتقال على الشاشة.
    func test255AFailedScheduleSaysWhy() async {
        let centre = FakeCentre()
        centre.failOn = "sufra.reminder.x"
        let problem = await NotificationScheduler.sync([reminder("x")], centre: centre)
        XCTAssertEqual(problem, "التنبيه «تنبيه x» مش اتسجل على الموبايل. جرّب تاني.")
    }

    /// فشل تنبيهين بيقول صيغة الجمع ويسمّي الاتنين.
    func test255TwoFailedSchedulesSayPlural() async {
        let centre = FakeCentre()
        centre.failOnIDs = ["sufra.reminder.x", "sufra.reminder.y"]
        let problem = await NotificationScheduler.sync([reminder("x"), reminder("y")], centre: centre)
        XCTAssertEqual(problem, "التنبيهات دي مش اتسجلت على الموبايل: تنبيه x، تنبيه y. جرّب تاني.")
    }
}

// MARK: - ٢٥٥ — الوقت: يوم الدفتر بالقاهرة

extension P7ServicesTests {

    /// ٢٣:٣٠ في القاهرة على جهاز بتوقيت تاني: اليوم اللي بيتكتب هو يوم القاهرة.
    func test255TheBookDayIsCairoWhateverTheDeviceZone() throws {
        let cairo = try XCTUnwrap(TimeZone(identifier: "Africa/Cairo"))
        let tokyo = try XCTUnwrap(TimeZone(identifier: "Asia/Tokyo"))
        var parts = DateComponents()
        parts.year = 2026; parts.month = 12; parts.day = 18; parts.hour = 23; parts.minute = 30
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = cairo
        let instant = try XCTUnwrap(cal.date(from: parts))

        XCTAssertEqual(BooksTime.today(instant), "2026-12-18", "يوم الدفتر يوم القاهرة")
        XCTAssertEqual(BooksTime.day(instant), "2026-12-18")
        // نفس اللحظة بتوقيت طوكيو يوم تاني — وده اللي التطبيق مابيستخدمهوش في الدفتر
        XCTAssertEqual(DayText.day(instant, zone: tokyo), "2026-12-19")
    }

    /// اليوم المخزّن بيتقرا تاني بتوقيت الدفتر.
    func test255AStoredDayReadsBackInTheBookZone() throws {
        let back = try XCTUnwrap(BooksTime.date("2026-12-18"))
        XCTAssertEqual(BooksTime.day(back), "2026-12-18")
    }

    /// تذكير الكتيبة معلّق بساعة الكتيبة: جهاز بتوقيت تاني ما بيرنّش في وقت تاني.
    func test255RemindersAreAnchoredToTheBookZone() {
        let reminder = Reminder(id: "close", kind: .monthClose, enabled: true,
                                title: "قفل الشهر", body: "نص", day: 1, hour: 20)
        let parts = Reminders.components(reminder)
        XCTAssertEqual(parts.timeZone?.identifier, BooksTime.zoneIdentifier)
        XCTAssertEqual(parts.hour, 20)
        XCTAssertEqual(parts.day, 1)
    }
}
