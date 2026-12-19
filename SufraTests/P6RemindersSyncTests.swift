import XCTest
@testable import Sufra

/// ٣٩ — التنبيهات مابتبدأش لوحدها. و٣٩ب — «مرة واحدة» بيرجع يرن، والمزامنة الجزئية بتسيب الباقي مطفي.
///
/// السيناريو (اتكتب قبل الكود): تنبيه مفعّل يفضل مجدول بعد قفل التطبيق وفتحه، ويتجدول تاني لما ترجع
/// من الخلفية. و«مرة واحدة» رن خلاص مايرنش تاني. وفشل تنبيه واحد مايمنعش الباقي، والشاشة تقول أي
/// واحد فشل. العيب: المزامنة كانت بتتنادى من شاشة التنبيهات بس، و«مرة واحدة» مالهاش علم إتمام،
/// والمزامنة كانت بترجع على أول فشل بعد ما مسحت الكل.
final class P6RemindersSyncTests: XCTestCase {

    private func free(once: Bool, enabled: Bool = true, handed: Double? = nil) -> Reminder {
        var reminder = Reminder(id: "free", kind: .free, enabled: enabled,
                                title: "تنبيه", body: "اشرب مية", hour: 9, once: once)
        reminder.onceHandedAt = handed
        return reminder
    }

    func testLaunchAndComingBackAreSyncPoints() {
        XCTAssertTrue(Reminders.needsSync(.launch), "الإقلاع كان ناقص")
        XCTAssertTrue(Reminders.needsSync(.foreground), "الرجوع من الخلفية كان ناقص")
        XCTAssertTrue(Reminders.needsSync(.edit))
    }

    func testAReminderHeTurnedOffIsNotScheduled() {
        XCTAssertFalse(Reminders.shouldSchedule(free(once: false, enabled: false)))
    }

    func testADailyReminderIsScheduledEveryTime() {
        XCTAssertTrue(Reminders.shouldSchedule(free(once: false)))
    }

    func testAOnceReminderThatWasHandedOverIsNotHandedOverAgain() {
        XCTAssertFalse(Reminders.shouldSchedule(free(once: true, handed: 1_767_000_000_000)),
                       "«مرة واحدة» رن خلاص، ومزامنة تانية مايعيدهوش")
    }

    func testAOnceReminderThatNeverRanIsStillScheduled() {
        XCTAssertTrue(Reminders.shouldSchedule(free(once: true)))
    }

    func testMarkingHandedTouchesOnlyTheOnceRemindersThatWent() {
        let list = [free(once: true), free(once: false)]
        let marked = Reminders.markedHanded(list, at: 42)
        XCTAssertEqual(marked[0].onceHandedAt, 42, "اللي ادا للجهاز بيتعلم")
        XCTAssertNil(marked[1].onceHandedAt, "اليومي مابيتعلمش، هو بيفضل يترن")
    }

    func testMarkingHandedLeavesADisabledReminderAlone() {
        let marked = Reminders.markedHanded([free(once: true, enabled: false)], at: 42)
        XCTAssertNil(marked[0].onceHandedAt, "المطفي مابيتدا للجهاز أصلًا")
    }

    func testTheMarkSurvivesBeingStoredAndReadBack() {
        let marked = Reminders.markedHanded([free(once: true)], at: 1_767_000_000_000)
        guard let data = Reminders.data(marked) else { return XCTFail("مش اتحفظ") }
        let read = Reminders.load(data)
        XCTAssertEqual(read.first { $0.id == "free" }?.onceHandedAt, 1_767_000_000_000)
    }
}
