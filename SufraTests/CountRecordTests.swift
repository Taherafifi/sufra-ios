import XCTest
@testable import Sufra

/// عدّ الخزنة: the recorded count is compared with what the books expected **when it was taken**,
/// not with the drawer as it stands now.
///
/// The case the item names: the book held 500 on the 10th, the drawer was counted at 480, and a
/// 50-pound payment came in on the 12th. Comparing the count with the drawer now says 70 short —
/// 20 real and 50 that arrived after the count. A count recorded before the expected figure was
/// kept shows no difference at all rather than a made-up one.
final class CountRecordTests: XCTestCase {

    private func raw(_ counted: Any?, expected: Any? = nil, day: Any? = nil) -> [String: Any] {
        var out: [String: Any] = [:]
        if let counted { out["count"] = counted }
        if let expected { out["countExp"] = expected }
        if let day { out["countD"] = day }
        return out
    }

    func testCountIsComparedWithTheBooksExpectedFigure() {
        let saved = CountRecord.read(raw(480.0, expected: 500.0, day: "2026-12-10"))
        XCTAssertNotNil(saved)
        let comparison = CountRecord.comparison(saved!, bookNow: 550)

        XCTAssertEqual(comparison.diff ?? 0, -20, accuracy: 0.001)
        XCTAssertEqual(comparison.movedSince ?? 0, 50, accuracy: 0.001)
        XCTAssertTrue(comparison.message.contains("ناقص " + NumberText.plain(20)), comparison.message)
        XCTAssertTrue(comparison.message.contains(NumberText.plain(500)), comparison.message)
        XCTAssertTrue(comparison.message.contains("زاد " + NumberText.plain(50)), comparison.message)
        XCTAssertTrue(comparison.message.contains("2026-12-10"), comparison.message)
        // the figure the old screen showed: 480 against 550
        XCTAssertFalse(comparison.message.contains(NumberText.plain(70)), comparison.message)
    }

    /// A count recorded before the expected figure was kept has nothing to compare against, and
    /// nothing is shown: it does not fall back to the drawer now.
    func testOldCountWithNoExpectedShowsNoDifference() {
        let saved = CountRecord.read(raw(480.0))
        XCTAssertNotNil(saved)
        XCTAssertNil(saved!.expected)

        let comparison = CountRecord.comparison(saved!, bookNow: 550)
        XCTAssertNil(comparison.diff)
        XCTAssertNil(comparison.movedSince)
        XCTAssertTrue(comparison.message.contains("مش مسجّل"), comparison.message)
        XCTAssertFalse(comparison.message.contains("ناقص"), comparison.message)
        XCTAssertFalse(comparison.message.contains("زيادة"), comparison.message)
        XCTAssertFalse(comparison.message.contains(NumberText.plain(70)), comparison.message)
    }

    func testMatchingCountSaysSo() {
        let saved = CountRecord.read(raw(500.0, expected: 500.0))!
        let comparison = CountRecord.comparison(saved, bookNow: 500)
        XCTAssertEqual(comparison.diff ?? 1, 0, accuracy: 0.001)
        XCTAssertEqual(comparison.movedSince ?? 1, 0, accuracy: 0.001)
        XCTAssertTrue(comparison.message.contains("مطابق"), comparison.message)
        XCTAssertFalse(comparison.message.contains("بعد العدّ"), comparison.message)
    }

    func testCountAboveTheBookIsASurplus() {
        let saved = CountRecord.read(raw(520.0, expected: 500.0))!
        let comparison = CountRecord.comparison(saved, bookNow: 500)
        XCTAssertEqual(comparison.diff ?? 0, 20, accuracy: 0.001)
        XCTAssertTrue(comparison.message.contains("زيادة " + NumberText.plain(20)), comparison.message)
    }

    func testBookThatMovedDownAfterTheCount() {
        let saved = CountRecord.read(raw(480.0, expected: 500.0))!
        let comparison = CountRecord.comparison(saved, bookNow: 450)
        XCTAssertEqual(comparison.diff ?? 0, -20, accuracy: 0.001)
        XCTAssertEqual(comparison.movedSince ?? 0, -50, accuracy: 0.001)
        XCTAssertTrue(comparison.message.contains("نقص " + NumberText.plain(50)), comparison.message)
    }

    /// The count can arrive as a number or as the text the older documents hold.
    func testTextCountReads() {
        let saved = CountRecord.read(raw("1,480", expected: "1,500", day: "2026-12-10"))
        XCTAssertNotNil(saved)
        XCTAssertEqual(saved!.counted, 1480, accuracy: 0.001)
        XCTAssertEqual(saved!.expected ?? 0, 1500, accuracy: 0.001)
        let comparison = CountRecord.comparison(saved!, bookNow: 1500)
        XCTAssertEqual(comparison.diff ?? 0, -20, accuracy: 0.001)
    }

    /// No count at all, and the cleared count a reopen leaves behind.
    func testNoCountIsNil() {
        XCTAssertNil(CountRecord.read([:]))
        XCTAssertNil(CountRecord.read(raw("")))
        XCTAssertNil(CountRecord.read(["count": NSNull()]))
    }
}
