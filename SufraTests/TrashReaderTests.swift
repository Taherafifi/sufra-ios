import XCTest
@testable import Sufra

/// The trash shows every row the manager deleted (item 45).
///
/// The reader used to keep a row only when it carried a deletion time, and only when its payload was
/// a document. A row without either was filtered out of the screen — which is a silent permanent
/// delete of the one place a mistake is supposed to be recoverable from.
final class TrashReaderTests: XCTestCase {

    private let now: Double = 1_800_000_000_000  // a fixed instant, in milliseconds

    func testARowWithNoDeletionTimeIsKept() {
        XCTAssertTrue(TrashView.kept(nil, now: now), "no time is not an expiry")
        XCTAssertTrue(TrashView.kept(0, now: now), "a zero time is not an expiry either")
    }

    func testARowInsideItsThirtyDaysIsKept() {
        let day = 24.0 * 3600 * 1000
        XCTAssertTrue(TrashView.kept(now - 29 * day, now: now))
        XCTAssertFalse(TrashView.kept(now - 31 * day, now: now), "past thirty days it has gone")
    }

    /// Two rows with no id are told apart by when they went and what they were, never by a label.
    func testRowsWithoutAnIdKeepTheirOwnIdentity() {
        let a: [String: Any] = ["kind": "spend", "at": 1_700_000_000_000.0, "label": "سداد"]
        let b: [String: Any] = ["kind": "spend", "at": 1_700_000_060_000.0, "label": "سداد"]
        XCTAssertNotEqual(TrashView.key(a), TrashView.key(b))
        XCTAssertEqual(TrashView.key(a), TrashView.key(a))
    }

    func testARowWithAnIdIsKeyedByIt() {
        let row: [String: Any] = ["id": "sp1", "kind": "spend", "at": 1_700_000_000_000.0]
        XCTAssertEqual(TrashView.key(row), "sp1")
    }
}
