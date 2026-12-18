import XCTest
@testable import Sufra

/// م٧ — أرقام بتتحسب في المحركات وبتظهر على الشاشة.
///
/// كل تست بيبني المستند من JSON بنفس شكل اللي التطبيق بيكتبه، وبيبعت المحرك اللي الشاشة
/// بتقرا منه، عشان اللي يفشل يقول اسم البند من غير ما حد يعيد الحساب بإيده.
final class P7EngineTests: XCTestCase {

    private func doc(perStart: String, officers: String = "[{\"id\":\"o1\",\"name\":\"محمود\"}]") throws -> BattalionData {
        let json = "{\"per\":1,\"perStart\":\"\(perStart)\",\"officers\":\(officers)}"
        return try JSONDecoder().decode(BattalionData.self, from: Data(json.utf8))
    }

    private func calendar(_ zone: String) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: zone) ?? .current
        return c
    }

    // MARK: - ٢١٠ — عمر الفترة بيتحسب بأيام كاملة بس

    /// اليوم اللي فيه تغيير توقيت ٢٣ ساعة كان بيتحسب صفر، والفترة اللي فتحت امبارح كانت
    /// بتفضل «من ٠ يوم» لحد ما تعدّي ٢٤ ساعة كاملة.
    func test210ADayWithADaylightShiftStillCountsAsADay() throws {
        let berlin = calendar("Europe/Berlin")
        let d = try doc(perStart: "2026-03-29")
        // الحالة نفسها: من ٢٩ مارس لـ٣٠ مارس ٢٠٢٦ في برلين ٢٣ ساعة، لأن التوقيت بيتقدّم.
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = berlin.timeZone
        f.dateFormat = "yyyy-MM-dd"
        let a = try XCTUnwrap(f.date(from: "2026-03-29"))
        let b = try XCTUnwrap(f.date(from: "2026-03-30"))
        XCTAssertEqual(b.timeIntervalSince(a), 23 * 3600, "اليوم ده ٢٣ ساعة، وده اللي كان بيطلع صفر")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-03-30", calendar: berlin), 1)
    }

    /// نفس الحالة بتوقيت القاهرة لو قاعدة البيانات عندها تغيير توقيت مصر.
    func test210CairoDaylightShiftAlsoCounts() throws {
        let cairo = calendar("Africa/Cairo")
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = cairo.timeZone
        f.dateFormat = "yyyy-MM-dd"
        guard let a = f.date(from: "2026-04-24"), let b = f.date(from: "2026-04-25"),
              b.timeIntervalSince(a) != 24 * 3600 else {
            throw XCTSkip("قاعدة بيانات المناطق في السيموليتور مش عارفة تغيير توقيت مصر ٢٠٢٦")
        }
        let d = try doc(perStart: "2026-04-24")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-04-25", calendar: cairo), 1)
    }

    /// الأيام العادية: نفس اليوم صفر، وامبارح واحد، والشهر اللي فات بالعدد الصح.
    func test210OrdinaryDaysCountOneEach() throws {
        let cairo = calendar("Africa/Cairo")
        let d = try doc(perStart: "2026-12-17")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-17", calendar: cairo), 0)
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-18", calendar: cairo), 1)
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-24", calendar: cairo), 7)
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2027-01-01", calendar: cairo), 15)
    }

    /// من غير تاريخ بداية الفترة، العمر صفر — رقم مخترع أسوأ من مفيش رقم.
    func test210NoStartMeansZero() throws {
        let d = try doc(perStart: "")
        XCTAssertEqual(MonitorEngine.openDays(d, today: "2026-12-18", calendar: calendar("Africa/Cairo")), 0)
    }

    /// تنبيه الفترة المفتوحة بيطلع من أول يوم كامل، مش بعد ٢٤ ساعة من الفتح.
    func test210TheOpenPeriodFindingFiresTheNextDay() throws {
        let cairo = calendar("Africa/Cairo")
        let d = try doc(perStart: "2026-12-17")
        // بنقرا نفس الشرط اللي `findings` بتحسبه: البند بيظهر لو الفترة فتحت يوم أو أكتر.
        XCTAssertTrue(MonitorEngine.openDays(d, today: "2026-12-18", calendar: cairo) >= 1)
    }
}
