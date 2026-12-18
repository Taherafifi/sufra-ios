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

        func pendingIdentifiers() async -> [String] { pending }

        func cancel(_ identifiers: [String]) { cancelled += identifiers }

        func add(_ request: ReminderRequest) async throws {
            if request.id == failOn { throw NSError(domain: "test", code: 1) }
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
        XCTAssertEqual(problem, "التنبيه «تنبيه x» مش اتسجل على الموبايل.")
    }
}
