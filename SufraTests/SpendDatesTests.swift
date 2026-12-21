import XCTest
@testable import Sufra

/// تاريخ المصروف وفترته: the day and the month the drawer counts it in are the same month.
///
/// A day picked before the current month began used to be written with the current period, so the
/// drawer took the money out of a month the day does not belong to — and that month is closed.
final class SpendDatesTests: XCTestCase {

    func testADayBeforeTheMonthStartedIsRefused() {
        let problem = SpendDates.problem(date: "2026-12-28", periodStart: "2027-01-01")
        XCTAssertEqual(problem, "التاريخ 2026-12-28 قبل بداية الشهر الحالي (2027-01-01) — الشهر ده مقفول، والفلوس مابتمشيش فيه. اختار تاريخ من الشهر الحالي.")
    }

    func testADayInsideTheMonthPasses() {
        XCTAssertNil(SpendDates.problem(date: "2027-01-15", periodStart: "2027-01-01"))
        XCTAssertNil(SpendDates.problem(date: "2027-01-01", periodStart: "2027-01-01"))
    }

    /// A document that does not carry a period start cannot be judged, and is not refused for it.
    func testNoPeriodStartMeansNoJudgement() {
        XCTAssertNil(SpendDates.problem(date: "2026-12-28", periodStart: ""))
        XCTAssertNil(SpendDates.problem(date: "", periodStart: "2027-01-01"))
    }

    /// النداءان الجديدان (`payOfficer` و`recordSettle`) بيحلّوا اليوم الفاضي لـ«النهاردة» قبل
    /// ما يسألوا: القاعدة بتتحكم على اليوم اللي بيتكتب في الصف، مش على خانة فاضية. التست ده
    /// بيثبّت العقد اللي بيتكا عليه: الفاضي مش مرفوض، واليوم اللي قبله مرفوض.
    func testAnEmptyDayIsTheCallersToResolveNotTheRules() {
        XCTAssertNil(SpendDates.problem(date: "", periodStart: "2026-12-01"))
        XCTAssertNotNil(SpendDates.problem(date: "2026-11-30", periodStart: "2026-12-01"))
    }

    // MARK: the row's own period

    /// A spend with no period is not a closed month's row, and the screen no longer says it is.
    /// These read `SpendEngine`, which needs the balance engine: they run in CI only.
    private func spend(_ json: String) throws -> Spend {
        try JSONDecoder().decode(Spend.self, from: Data(json.utf8))
    }

    func testARowWithNoPeriodIsNotCalledClosed() throws {
        let row = try spend(#"{"id":"s1","who":"نجار","a":100,"d":"2026-12-20","p":0}"#)
        let problem = SpendEngine.deleteProblem(row, currentPeriod: 4)
        XCTAssertEqual(problem, "السطر ده مالوش فترة مسجّلة — عيب في السطر نفسه، ومينفعش يتمسح من هنا.")
        XCTAssertFalse((problem ?? "").contains("فترة مقفولة"))
    }

    func testARowFromAClosedMonthStillSaysSo() throws {
        let row = try spend(#"{"id":"s2","who":"نجار","a":100,"d":"2026-12-20","p":3}"#)
        XCTAssertEqual(SpendEngine.deleteProblem(row, currentPeriod: 4),
                       "السطر ده من فترة مقفولة، ومينفعش يتمسح من هنا.")
    }
}
