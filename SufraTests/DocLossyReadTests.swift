import XCTest
@testable import Sufra

/// The document keeps what it holds (item 77ب).
///
/// A row that is not an object made `as? [[String: Any]] ?? []` fail on the whole array, so the next
/// write put its one row where every row used to be.
final class DocLossyReadTests: XCTestCase {

    private func data(_ json: String) -> Data { Data(json.utf8) }

    private func document(_ json: String) throws -> BattalionData {
        try JSONDecoder().decode(BattalionData.self, from: data(json))
    }

    // MARK: 77ب — an array read row by row

    func testAReadableArrayGivesEveryRow() {
        let read = DocRows.read([["id": "a"], ["id": "b"]])
        XCTAssertEqual(read.rows.count, 2)
        XCTAssertEqual(read.rejected, 0)
    }

    func testOneEntryThatIsNotARowIsCountedAndTheRestKept() {
        let read = DocRows.read([["id": "a"], NSNull(), ["id": "b"]])
        XCTAssertEqual(read.rows.count, 2, "the two rows that are rows are still read")
        XCTAssertEqual(read.rejected, 1, "the entry that is not a row is counted, not swallowed")
    }

    /// The guard every writer now uses: an array it cannot read whole is an array it must not write.
    func testAWriterRefusesAnArrayItCannotReadWhole() {
        XCTAssertNil(DocRows.writable([["id": "a"], NSNull()]),
                     "writing over this array would drop a row nobody could read")
        XCTAssertEqual(DocRows.writable([["id": "a"], ["id": "b"]])?.count, 2)
        XCTAssertEqual(DocRows.writable(nil)?.count, 0, "a missing array is an empty one, not a refusal")
    }

    /// What the day close does now: a ledger with a `null` in it is refused whole, never read as
    /// the single row it could still parse.
    func testTheDayCloseRefusesALedgerWithANullRatherThanWritingOverIt() {
        let doc: [String: Any] = [
            "days": [["d": "2026-12-18", "cash": 900.0], NSNull()],
            "cl": [["id": "c1", "a": 40.0]]
        ]
        XCTAssertNil(DocRows.writable(doc, "days"))
        XCTAssertEqual(DocRows.read(doc, "days").rows.count, 1)
        XCTAssertEqual(DocRows.read(doc, "days").rejected, 1)
        XCTAssertEqual(DocRows.writable(doc, "cl")?.count, 1, "the clean array is untouched by the bad one")
    }
}
