import XCTest
@testable import Sufra

/// ١٧٨ — التاريخ خانة كتابة حرة بدل منتقي.
///
/// السيناريو (اتكتب قبل الكود): اكتب في خانة التاريخ «2026-02-30». المطلوب إن اليوم ده مايتقبلش،
/// لأن الشهر التاني مالهوش يوم ٣٠. اللي كان بيحصل: الخانة بتاخد أي نص، والشاشة بتحفظه.
final class P6DayPickTests: XCTestCase {

    func testADayThatDoesNotExistIsNotADate() {
        XCTAssertNil(DayPick.date("2026-02-30"), "٣٠ فبراير مش يوم")
        XCTAssertNil(DayPick.date("2026-13-01"), "مفيش شهر ١٣")
        XCTAssertNil(DayPick.date("2026-04-31"), "أبريل ٣١ يوم")
    }

    func testARealDayIsADate() {
        XCTAssertNotNil(DayPick.date("2026-12-18"))
        XCTAssertEqual(DayPick.day(DayPick.date("2026-12-18")!), "2026-12-18")
    }

    func testTheLeapDayFollowsTheYear() {
        XCTAssertNotNil(DayPick.date("2028-02-29"), "٢٠٢٨ سنة كبيسة")
        XCTAssertNil(DayPick.date("2026-02-29"), "٢٠٢٦ مش كبيسة")
    }

    func testNonsenseIsRefusedWithALineHeCanActOn() {
        XCTAssertNil(DayPick.date("بكرة"))
        XCTAssertNil(DayPick.date("18/12/2026"))
        XCTAssertNil(DayPick.date(""))
        XCTAssertEqual(DayPick.problem("2026-02-30"), "التاريخ مش مظبوط. اختاره من المنتقي.")
        XCTAssertNil(DayPick.problem("2026-12-18"))
    }
}
