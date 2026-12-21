import XCTest
@testable import Sufra

/// F-08: البوابة كانت بتقارن التاريخ نصًّا ببداية الشهر وبس، فتاريخ مشوّه زي `2026-13-40` كان
/// بيعدّي في كل المسارات غير الوجبات. الفحص بقى جوّه البوابة نفسها (`SpendDates`)، ومكانه واحد.
final class SpendDatesDayTests: XCTestCase {

    private let start = "2026-12-01"

    func testAMalformedDayIsRefusedByTheGate() {
        for bad in ["2026-13-40", "2026-02-30", "2026-04-31"] {
            XCTAssertNotNil(SpendDates.problem(date: bad, periodStart: start),
                            "«\(bad)» عدّى من البوابة")
        }
    }

    func testARealDayPassesTheGate() {
        XCTAssertNil(SpendDates.problem(date: "2026-12-15", periodStart: start))
        XCTAssertNil(SpendDates.problem(date: "2026-12-01", periodStart: start))
    }

    /// الوجبات بقت على نفس البوابة: نفس النص بالحرف، مش نسخة تانية.
    func testTheMealPathUsesTheSameGate() {
        for bad in ["2026-13-40", "2026-02-30"] {
            XCTAssertEqual(MealWriter.dayProblem(bad), SpendDates.dayProblem(bad))
            XCTAssertNotNil(MealWriter.dayProblem(bad))
        }
        XCTAssertNil(MealWriter.dayProblem("2026-12-15"))
    }
}
